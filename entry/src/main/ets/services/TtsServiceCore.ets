import { FeedbackState, FeedbackTracker } from '../model/FeedbackState'

/** 假引擎 / 真引擎统一端口（由 TtsService 用 CoreSpeechKit 实现，测试用 Fake 实现） */
export interface TtsEngineListener {
  onStart: (requestId: string) => void
  onComplete: (requestId: string, type: number) => void
  onStop: (requestId: string) => void
  onError: (requestId: string, code: number, message: string) => void
}

export interface TtsEnginePort {
  setListener(listener: TtsEngineListener): void
  speak(text: string, requestId: string, queueMode: number): void
  stop(): void
  shutdown(): void
}

export interface TtsEngineFactory {
  /** isAborted 在销毁后返回 true；实现方应在 preferred 失败后、创建回退音色前检查它 */
  create(isAborted: () => boolean): Promise<TtsEnginePort>
}

export interface TtsScheduler {
  setTimeout(callback: () => void, ms: number): number
  clearTimeout(id: number): void
}

export class SystemTtsScheduler implements TtsScheduler {
  setTimeout(callback: () => void, ms: number): number {
    return setTimeout(callback, ms)
  }

  clearTimeout(id: number): void {
    clearTimeout(id)
  }
}

const WATCHDOG_TERMINAL: number = 0
const WATCHDOG_STOP: number = 1

/**
 * TTS 服务核心逻辑（纯 ArkTS，不依赖任何 @kit API，可在 Host 侧用假引擎 + 假时钟测试）。
 *
 * 关键模型：
 * - 逻辑通道（FeedbackTracker）：当前 UI 请求的状态与 requestId；
 * - 物理通道（engineRequestId）：最后一次真正提交给引擎、且尚未收到终态的请求。
 *   两者可以不同：例如 A 正在播放时发起了 B，但 B 还没派发给引擎就被取消，
 *   此时物理通道仍是 A，stop() 必须触达 engine.stop()。
 *
 * 看门狗：
 * - speak 时启动终态看门狗；onStart 只重启终态看门狗，绝不清空；
 * - stop 时从停止动作开始重新计时停止看门狗；
 * - timer generation 防止旧 timer 回调影响新状态；
 * - 超时只进入 UNCONFIRMED / STOP_UNCONFIRMED，不宣布播完或失败；迟到的真实回调仍可收敛。
 */
export class TtsServiceCore {
  private factory: TtsEngineFactory
  private scheduler: TtsScheduler
  private watchdogMs: number
  private engine: TtsEnginePort | null = null
  private engineTask: Promise<TtsEnginePort> | null = null
  private disposed: boolean = false
  private engineRequestId: string = ''
  private watchdog: number = -1
  private watchdogSeq: number = 0
  private tracker: FeedbackTracker = new FeedbackTracker()
  private seq: number = 0
  private listener: (state: FeedbackState) => void = (state: FeedbackState): void => {}

  constructor(factory: TtsEngineFactory, scheduler: TtsScheduler, watchdogMs: number = 15000) {
    this.factory = factory
    this.scheduler = scheduler
    this.watchdogMs = watchdogMs
  }

  setStateListener(listener: (state: FeedbackState) => void): void {
    this.listener = listener
  }

  getState(): FeedbackState {
    return this.tracker.getState()
  }

  isSpeaking(): boolean {
    return this.tracker.mayBeActive()
  }

  /** 发起一次朗读；是否真正播完由引擎回调决定，本方法不阻塞调用方 */
  speak(text: string): void {
    if (text === '' || this.disposed) {
      return
    }
    // 新提示优先：旧逻辑请求立即失效（其引擎侧播放由 queueMode=1 抢占）
    if (this.tracker.isBusy()) {
      this.tracker.cancel()
    }
    this.seq = this.seq + 1
    const requestId: string = `tj-tts-${Date.now()}-${this.seq}`
    if (!this.tracker.begin(requestId)) {
      return
    }
    this.armWatchdog(requestId, WATCHDOG_TERMINAL)
    this.notifyState()
    this.startSpeech(text, requestId)
  }

  private async startSpeech(text: string, requestId: string): Promise<void> {
    try {
      const engine: TtsEnginePort = await this.ensureEngine()
      if (this.disposed) {
        return
      }
      // 引擎初始化期间可能已被取消，或被更新的请求取代
      if (this.tracker.getRequestId() !== requestId || !this.tracker.isBusy()) {
        return
      }
      engine.speak(text, requestId, 1)
      // 只有 speak 正常提交后才登记为新的物理请求；若调用抛错，物理通道仍保留之前的请求
      this.engineRequestId = requestId
    } catch (e) {
      if (this.tracker.onError(requestId)) {
        this.clearWatchdog()
        this.notifyState()
      }
    }
  }

  private async ensureEngine(): Promise<TtsEnginePort> {
    if (this.engine !== null) {
      return this.engine
    }
    if (this.disposed) {
      throw new Error('TTS service disposed')
    }
    if (this.engineTask === null) {
      const isAborted: () => boolean = (): boolean => {
        return this.disposed
      }
      this.engineTask = this.factory.create(isAborted).then((engine: TtsEnginePort): TtsEnginePort => {
        if (this.disposed) {
          this.shutdownEngineQuietly(engine)
          throw new Error('TTS service disposed')
        }
        try {
          engine.setListener(this.buildEngineListener())
        } catch (e) {
          this.shutdownEngineQuietly(engine)
          throw new Error('TTS setListener failed')
        }
        this.engine = engine
        return engine
      })
    }
    const pending: Promise<TtsEnginePort> = this.engineTask
    try {
      return await pending
    } finally {
      if (this.engineTask === pending) {
        this.engineTask = null
      }
    }
  }

  private buildEngineListener(): TtsEngineListener {
    const core: TtsServiceCore = this
    const listener: TtsEngineListener = {
      onStart: (requestId: string): void => {
        core.handleStart(requestId)
      },
      onComplete: (requestId: string, type: number): void => {
        core.handleComplete(requestId, type)
      },
      onStop: (requestId: string): void => {
        core.handleStop(requestId)
      },
      onError: (requestId: string, code: number, message: string): void => {
        core.handleError(requestId)
      }
    }
    return listener
  }

  private handleStart(requestId: string): void {
    if (this.tracker.onStart(requestId)) {
      // 关键：onStart 不能清空看门狗；重新武装终态看门狗，丢失终态时仍能进入 UNCONFIRMED
      this.armWatchdog(requestId, WATCHDOG_TERMINAL)
      this.notifyState()
    }
  }

  private handleComplete(requestId: string, type: number): void {
    // type 0 = 合成结束；type 1 = 播报结束
    if (type !== 1) {
      return
    }
    const physicalMatch: boolean = this.engineRequestId === requestId
    if (physicalMatch) {
      this.engineRequestId = ''
    } else if (this.tracker.getRequestId() === this.engineRequestId && !this.tracker.mayBeActive()) {
      // 当前登记的物理请求已报错/逻辑已终止，收到旧物理请求 A 的结束回调说明通道已空闲
      this.engineRequestId = ''
    }
    let changed: boolean = false
    if (this.tracker.getRequestId() === requestId) {
      changed = this.tracker.onComplete(requestId)
    } else if (physicalMatch) {
      // 旧物理请求自然结束：绝不能把已取消/未派发的当前逻辑请求标为 COMPLETED
      changed = this.tracker.markStoppedByExternal()
    }
    if (changed) {
      this.clearWatchdog()
      this.notifyState()
    }
  }

  private handleStop(requestId: string): void {
    const physicalMatch: boolean = this.engineRequestId === requestId
    if (physicalMatch) {
      this.engineRequestId = ''
    } else if (this.tracker.getRequestId() === this.engineRequestId && !this.tracker.mayBeActive()) {
      // 当前登记的物理请求已报错/逻辑已终止，旧请求的 onStop 也说明引擎已停止
      this.engineRequestId = ''
    }
    let changed: boolean = false
    if (this.tracker.getRequestId() === requestId) {
      changed = this.tracker.onStop(requestId)
    } else if (physicalMatch) {
      changed = this.tracker.markStoppedByExternal()
    }
    if (changed) {
      this.clearWatchdog()
      this.notifyState()
    }
  }

  private handleError(requestId: string): void {
    // onError 只证明请求报错，不证明硬件已经停止：不清除 engineRequestId，
    // 保留物理通道“仍可能发声”，让 stop()/重置可以继续重试 engine.stop()。
    const physicalMatch: boolean = this.engineRequestId === requestId
    let changed: boolean = false
    if (this.tracker.getRequestId() === requestId) {
      changed = this.tracker.onError(requestId)
    } else if (physicalMatch) {
      changed = this.tracker.failByExternal()
    }
    if (changed) {
      this.clearWatchdog()
      this.notifyState()
    }
  }

  /**
   * 停止当前朗读（含重试）：
   * - 逻辑状态在 活跃 / 停止中 / UNCONFIRMED / STOP_UNCONFIRMED 之一，或物理通道仍登记有请求时都必须处理；
   * - 只要物理通道仍可能发声（engineRequestId 非空），无论当前逻辑请求是否已派发，都要调用 engine.stop()；
   * - 物理通道空闲时可直接确认 STOPPED；物理停止抛错 → STOP_UNCONFIRMED；
   * - 停止成功以 onStop / type=1 为证据；停止中收到 onError 只进入 STOP_UNCONFIRMED（onError 不证明硬件已停，
   *   保留物理通道可能活跃并可重试）；看门狗超时同样 → STOP_UNCONFIRMED。
   */
  stop(): void {
    const physicalActive: boolean = this.engineRequestId !== ''
    const logicalMayBeActive: boolean = this.tracker.mayBeActive()
    if (!logicalMayBeActive && !physicalActive) {
      return
    }

    if (!logicalMayBeActive) {
      // 逻辑已终止，但物理通道可能仍在发声：尽力再次停止引擎（不改变终态 UI）
      this.tryStopEngineOnly()
      return
    }

    if (!this.tracker.isStopping()) {
      this.tracker.cancel()
    }
    this.notifyState()

    if (!physicalActive || this.engine === null) {
      // 物理通道没有可能正在播放的请求：无需等待硬件回执
      if (this.tracker.confirmStopped()) {
        this.clearWatchdog()
        this.notifyState()
      }
      return
    }

    // 物理通道可能仍在响：无论当前逻辑请求是否已派发，都必须触达 engine.stop()
    this.armWatchdog(this.tracker.getRequestId(), WATCHDOG_STOP)
    try {
      this.engine.stop()
    } catch (e) {
      this.clearWatchdog()
      if (this.tracker.markStopUnconfirmed()) {
        this.notifyState()
      }
    }
  }

  private tryStopEngineOnly(): void {
    if (this.engine === null) {
      return
    }
    try {
      this.engine.stop()
    } catch (e) {
      // 逻辑已是终态，这里没有 UI 状态可改；物理通道仍登记为可能活跃，后续仍可重试
    }
  }

  /** 释放引擎资源（页面销毁时调用），不再回调 UI listener */
  shutdown(): void {
    this.clearWatchdog()
    this.disposed = true
    this.tracker.reset()
    this.engineRequestId = ''
    this.listener = (state: FeedbackState): void => {}
    if (this.engine !== null) {
      const engine: TtsEnginePort = this.engine
      this.engine = null
      try {
        engine.stop()
      } catch (e) {
        // 忽略：仍继续尝试 shutdown
      }
      try {
        engine.shutdown()
      } catch (e) {
        // 忽略：引擎释放失败无法进一步处理
      }
    }
  }

  private shutdownEngineQuietly(engine: TtsEnginePort): void {
    try {
      engine.shutdown()
    } catch (e) {
      // 忽略：一次性释放失败
    }
  }

  private armWatchdog(requestId: string, mode: number): void {
    this.clearWatchdog()
    this.watchdogSeq = this.watchdogSeq + 1
    const gen: number = this.watchdogSeq
    this.watchdog = this.scheduler.setTimeout((): void => {
      this.onWatchdog(requestId, mode, gen)
    }, this.watchdogMs)
  }

  private clearWatchdog(): void {
    if (this.watchdog !== -1) {
      this.scheduler.clearTimeout(this.watchdog)
      this.watchdog = -1
    }
    this.watchdogSeq = this.watchdogSeq + 1
  }

  private onWatchdog(requestId: string, mode: number, gen: number): void {
    if (gen !== this.watchdogSeq) {
      return
    }
    this.watchdog = -1
    if (this.tracker.getRequestId() !== requestId) {
      return
    }
    if (mode === WATCHDOG_TERMINAL) {
      if (this.tracker.isBusy() && this.tracker.markUnconfirmed(requestId)) {
        this.notifyState()
      }
      return
    }
    if (this.tracker.isStopping() && this.tracker.markStopUnconfirmed()) {
      this.notifyState()
    }
  }

  private notifyState(): void {
    this.listener(this.tracker.getState())
  }
}
