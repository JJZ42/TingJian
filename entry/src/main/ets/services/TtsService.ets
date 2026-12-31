import { textToSpeech } from '@kit.CoreSpeechKit'
import { hilog } from '@kit.PerformanceAnalysisKit'
import { FeedbackState } from '../model/FeedbackState'
import {
  SystemTtsScheduler,
  TtsEngineFactory,
  TtsEngineListener,
  TtsEnginePort,
  TtsServiceCore
} from './TtsServiceCore'

const TAG = 'TtsService'
const ENGINE_NAME: string = 'TingJianTts'
const PERSON_RECOMMENDED: number = 13
const PERSON_LEGACY: number = 0

/** CoreSpeechKit 引擎的端口适配：把 textToSpeech 回调翻译为 TtsEngineListener */
class CoreSpeechEnginePort implements TtsEnginePort {
  private engine: textToSpeech.TextToSpeechEngine

  constructor(engine: textToSpeech.TextToSpeechEngine) {
    this.engine = engine
  }

  setListener(listener: TtsEngineListener): void {
    const speakListener: textToSpeech.SpeakListener = {
      onStart(requestId: string, response: textToSpeech.StartResponse): void {
        listener.onStart(requestId)
      },
      onComplete(requestId: string, response: textToSpeech.CompleteResponse): void {
        listener.onComplete(requestId, response.type)
      },
      onStop(requestId: string, response: textToSpeech.StopResponse): void {
        listener.onStop(requestId)
      },
      onError(requestId: string, errorCode: number, errorMessage: string): void {
        hilog.error(0x0001, TAG, `TTS onError: requestId=${requestId} code=${errorCode} message=${errorMessage}`)
        listener.onError(requestId, errorCode, errorMessage)
      }
    }
    this.engine.setListener(speakListener)
  }

  speak(text: string, requestId: string, queueMode: number): void {
    const extraParams: Record<string, Object> = {
      'queueMode': queueMode,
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
    this.engine.speak(text, params)
  }

  stop(): void {
    try {
      this.engine.stop()
    } catch (e) {
      hilog.error(0x0001, TAG, `TTS stop error: ${JSON.stringify(e)}`)
      throw new Error('TTS engine stop failed')
    }
  }

  shutdown(): void {
    try {
      this.engine.shutdown()
    } catch (e) {
      hilog.error(0x0001, TAG, `TTS shutdown error: ${JSON.stringify(e)}`)
      throw new Error('TTS engine shutdown failed')
    }
  }
}

/** CoreSpeechKit 引擎工厂：优先音色 13，失败回退 0；销毁后不再创建回退音色 */
class CoreSpeechEngineFactory implements TtsEngineFactory {
  async create(isAborted: () => boolean): Promise<TtsEnginePort> {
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
    let raw: textToSpeech.TextToSpeechEngine
    try {
      raw = await textToSpeech.createEngine(preferred)
    } catch (e) {
      hilog.warn(0x0001, TAG, `Recommended voice unavailable: ${JSON.stringify(e)}`)
      if (isAborted()) {
        throw new Error('TTS service disposed')
      }
      const fallback: textToSpeech.CreateEngineParams = {
        language: 'zh-CN',
        person: PERSON_LEGACY,
        online: 1,
        extraParams: extraParams
      }
      raw = await textToSpeech.createEngine(fallback)
    }
    return new CoreSpeechEnginePort(raw)
  }
}

/**
 * 离线文本转语音服务（CoreSpeechKit，online=1 离线模式）。
 * 本类仅做平台适配；全部状态/定时/并发/停止语义在纯逻辑 TtsServiceCore 中，
 * 由 Host 侧测试用注入的假引擎与假时钟覆盖。
 * CoreSpeechKit TTS 当前不支持模拟器，真机朗读与硬件回调时序仍需真机验证。
 */
export class TtsService {
  private core: TtsServiceCore = new TtsServiceCore(new CoreSpeechEngineFactory(), new SystemTtsScheduler())

  setStateListener(listener: (state: FeedbackState) => void): void {
    this.core.setStateListener(listener)
  }

  getState(): FeedbackState {
    return this.core.getState()
  }

  /** 发起一次朗读；是否真正播完由状态机回调决定，本方法不阻塞调用方 */
  speak(text: string): void {
    this.core.speak(text)
  }

  /** 停止当前朗读；在停止中/未确认状态下可重复调用以重试 */
  stop(): void {
    this.core.stop()
  }

  /** 释放引擎资源（页面销毁时调用），不再回调 UI listener */
  shutdown(): void {
    this.core.shutdown()
  }

  isSpeaking(): boolean {
    return this.core.isSpeaking()
  }
}
