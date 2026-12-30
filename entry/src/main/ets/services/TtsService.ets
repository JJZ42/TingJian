import { textToSpeech } from '@kit.CoreSpeechKit'
import { hilog } from '@kit.PerformanceAnalysisKit'
import { FeedbackState, FeedbackTracker } from '../model/FeedbackState'

const TAG = 'TtsService'
const ENGINE_NAME: string = 'TingJianTts'
const PERSON_RECOMMENDED: number = 13
const PERSON_LEGACY: number = 0
/** 短提示语的终态看门狗：超过该时长没有任何终态回调 → 状态未确认（不宣布播完/失败） */
const TTS_WATCHDOG_MS: number = 15000

/**
 * 离线文本转语音（CoreSpeechKit textToSpeech，online=1 为离线模式）。
 * - 状态机 FeedbackTracker 区分：未启用 / 已请求 / 播放中 / 停止中 / 已完成 / 已停止 /
 *   停止未确认 / 状态未确认 / 失败；
 * - 只接受当前 requestId 的回调，旧请求的迟到回调不会污染新状态；
 * - onComplete 的 type=1 才表示「播报结束」；type=0 只是合成结束；
 * - 取消请求先进入 STOPPING；收到 onStop 回执（或请求尚未提交给引擎）才进入 STOPPED；
 *   engine.stop() 抛错或长时间无回执则如实显示 停止未确认 / 状态未确认；
 * - 新提示优先：新的 speak 会使旧请求立即失效并以抢占模式（queueMode=1）播报；
 * - 引擎只创建一次：并发调用共享同一个 engineTask，页面销毁后到期的引擎会被释放；
 * - CoreSpeechKit TTS 当前不支持模拟器，引擎初始化或朗读失败会进入 FAILED 状态。
 */
export class TtsService {
  private engine: textToSpeech.TextToSpeechEngine | null = null
  private engineTask: Promise<textToSpeech.TextToSpeechEngine> | null = null
  private disposed: boolean = false
  private dispatched: boolean = false
  private watchdog: number = -1
  private tracker: FeedbackTracker = new FeedbackTracker()
  private seq: number = 0
  private listener: (state: FeedbackState) => void = (state: FeedbackState): void => {}

  setStateListener(listener: (state: FeedbackState) => void): void {
    this.listener = listener
  }

  getState(): FeedbackState {
    return this.tracker.getState()
  }

  /** 发起一次朗读；是否真正播完由状态机回调决定，本方法不阻塞调用方 */
  speak(text: string): void {
    if (text === '' || this.disposed) {
      return
    }
    // 新提示优先：旧请求立即进入 STOPPING，随后被新请求接管；旧回调按 requestId 被忽略
    if (this.tracker.isBusy()) {
      this.tracker.cancel()
    }
    this.seq = this.seq + 1
    const requestId: string = `tj-tts-${Date.now()}-${this.seq}`
    if (!this.tracker.begin(requestId)) {
      return
    }
    this.dispatched = false
    this.armWatchdog(requestId)
    this.notifyState()
    this.startSpeech(text, requestId)
  }

  private async startSpeech(text: string, requestId: string): Promise<void> {
    try {
      const engine: textToSpeech.TextToSpeechEngine = await this.ensureEngine()
      // 引擎初始化期间可能已被取消，或被更新的请求取代
      if (this.tracker.getRequestId() !== requestId || !this.tracker.isBusy()) {
        return
      }
      if (this.disposed) {
        return
      }
      const extraParams: Record<string, Object> = {
        'queueMode': 1,
        'speed': 1,
        'volume': 2,
        'pitch': 1,
        'languageContext': 'zh-CN',
        'audioType': 'pcm',
        'soundChannel': 3,
        'playType': 1
      }
      const params: textToSpeech.SpeakParams = {
        requestId: requestId,
        extraParams: extraParams
      }
      this.dispatched = true
      engine.speak(text, params)
    } catch (e) {
      hilog.error(0x0001, TAG, `TTS error: ${JSON.stringify(e)}`)
      if (this.tracker.onError(requestId)) {
        this.clearWatchdog()
        this.notifyState()
      }
    }
  }

  private async ensureEngine(): Promise<textToSpeech.TextToSpeechEngine> {
    if (this.engine !== null) {
      return this.engine
    }
    // 并发请求共享同一次引擎创建，避免快速「取消 → 重说」时创建多个引擎
    if (this.engineTask === null) {
      this.engineTask = this.createEngine()
    }
    const pending: Promise<textToSpeech.TextToSpeechEngine> = this.engineTask
    try {
      const engine: textToSpeech.TextToSpeechEngine = await pending
      if (this.disposed) {
        this.shutdownEngineQuietly(engine)
        throw new Error('TTS service disposed')
      }
      this.engine = engine
      return engine
    } finally {
      if (this.engineTask === pending) {
        this.engineTask = null
      }
    }
  }

  private async createEngine(): Promise<textToSpeech.TextToSpeechEngine> {
    const extraParams: Record<string, Object> = {
      'style': 'interaction-broadcast',
      'locate': 'CN',
      'name': ENGINE_NAME
    }
    const preferred: textToSpeech.CreateEngineParams = {
      language: 'zh-CN',
      person: PERSON_RECOMMENDED,
      online: 1, // 1 = 离线模式（0 在线模式当前不支持）
      extraParams: extraParams
    }
    let engine: textToSpeech.TextToSpeechEngine
    try {
      engine = await textToSpeech.createEngine(preferred)
    } catch (e) {
      hilog.warn(0x0001, TAG, `Recommended voice unavailable, fallback to person 0: ${JSON.stringify(e)}`)
      const fallback: textToSpeech.CreateEngineParams = {
        language: 'zh-CN',
        person: PERSON_LEGACY,
        online: 1,
        extraParams: extraParams
      }
      engine = await textToSpeech.createEngine(fallback)
    }
    try {
      engine.setListener(this.buildListener())
    } catch (e) {
      // setListener 注入失败：释放刚创建的引擎，避免泄漏
      this.shutdownEngineQuietly(engine)
      throw new Error('TTS setListener failed')
    }
    return engine
  }

  private shutdownEngineQuietly(engine: textToSpeech.TextToSpeechEngine): void {
    try {
      engine.shutdown()
    } catch (e) {
      hilog.warn(0x0001, TAG, `TTS dispose error: ${JSON.stringify(e)}`)
    }
  }

  private buildListener(): textToSpeech.SpeakListener {
    const service: TtsService = this
    const listener: textToSpeech.SpeakListener = {
      onStart(requestId: string, response: textToSpeech.StartResponse): void {
        if (service.tracker.onStart(requestId)) {
          service.clearWatchdog()
          service.notifyState()
        }
      },
      onComplete(requestId: string, response: textToSpeech.CompleteResponse): void {
        // type 0 = 合成结束；type 1 = 播报结束
        if (response.type === 1 && service.tracker.onComplete(requestId)) {
          service.clearWatchdog()
          service.notifyState()
        }
      },
      onStop(requestId: string, response: textToSpeech.StopResponse): void {
        if (service.tracker.onStop(requestId)) {
          service.clearWatchdog()
          service.notifyState()
        }
      },
      onError(requestId: string, errorCode: number, errorMessage: string): void {
        hilog.error(0x0001, TAG, `TTS onError: requestId=${requestId} code=${errorCode} message=${errorMessage}`)
        if (service.tracker.onError(requestId)) {
          service.clearWatchdog()
          service.notifyState()
        }
      }
    }
    return listener
  }

  /**
   * 停止当前朗读：
   * - 先进入 STOPPING（取消请求已生效，但不等同硬件已停）；
   * - 请求尚未提交给引擎时直接确认 STOPPED；
   * - 已提交则调用 engine.stop()，等待 onStop 回执才进入 STOPPED；抛错进入 STOP_UNCONFIRMED。
   */
  stop(): void {
    if (!this.tracker.isBusy()) {
      return
    }
    this.tracker.cancel()
    this.notifyState()
    if (!this.dispatched || this.engine === null) {
      if (this.tracker.confirmStopped()) {
        this.clearWatchdog()
        this.notifyState()
      }
      return
    }
    try {
      this.engine.stop()
    } catch (e) {
      hilog.error(0x0001, TAG, `TTS stop error: ${JSON.stringify(e)}`)
      if (this.tracker.markStopUnconfirmed()) {
        this.clearWatchdog()
        this.notifyState()
      }
    }
  }

  /** 释放引擎资源（页面销毁时调用），不再回调 UI listener */
  shutdown(): void {
    this.clearWatchdog()
    this.disposed = true
    this.tracker.reset()
    this.listener = (state: FeedbackState): void => {}
    if (this.engine !== null) {
      const engine: textToSpeech.TextToSpeechEngine = this.engine
      this.engine = null
      try {
        engine.stop()
      } catch (e) {
        hilog.error(0x0001, TAG, `TTS stop error: ${JSON.stringify(e)}`)
      }
      try {
        engine.shutdown()
      } catch (e) {
        hilog.error(0x0001, TAG, `TTS shutdown error: ${JSON.stringify(e)}`)
      }
    }
  }

  isSpeaking(): boolean {
    return this.tracker.isBusy()
  }

  private armWatchdog(requestId: string): void {
    this.clearWatchdog()
    this.watchdog = setTimeout((): void => {
      this.onWatchdog(requestId)
    }, TTS_WATCHDOG_MS)
  }

  private clearWatchdog(): void {
    if (this.watchdog !== -1) {
      clearTimeout(this.watchdog)
      this.watchdog = -1
    }
  }

  private onWatchdog(requestId: string): void {
    this.watchdog = -1
    if (this.tracker.getRequestId() !== requestId) {
      return
    }
    if (this.tracker.isBusy()) {
      if (this.tracker.markUnconfirmed(requestId)) {
        this.notifyState()
      }
      return
    }
    if (this.tracker.isStopping()) {
      if (this.tracker.markStopUnconfirmed()) {
        this.notifyState()
      }
    }
  }

  private notifyState(): void {
    this.listener(this.tracker.getState())
  }
}
