/** 语音反馈通道状态 */
export enum FeedbackState {
  IDLE = 'idle',
  REQUESTED = 'requested',
  PLAYING = 'playing',
  STOPPING = 'stopping',                  // 已请求停止，等待引擎停止回执
  COMPLETED = 'completed',
  STOPPED = 'stopped',
  STOP_UNCONFIRMED = 'stop_unconfirmed',  // 请求停止失败或超时，硬件是否已停未知
  UNCONFIRMED = 'unconfirmed',            // 超时未收到终态回调，是否播完/失败未知
  FAILED = 'failed'
}

/**
 * 反馈通道状态机：把「是否播完 / 是否已停 / 是否失败 / 状态是否可信」变成显式状态，
 * 并且只接受当前请求的回调，避免旧请求的迟到回调污染新状态。
 * 纯逻辑，不依赖任何鸿蒙 API。
 *
 * 重要语义：
 * - cancel() 只表示「取消请求已生效」（进入 STOPPING），不等同硬件已停止；
 * - STOPPING 期间收到 type=1 完成 / onStop / onError 都是真实终态证据，可收敛；
 * - UNCONFIRMED / STOP_UNCONFIRMED 表示「可能仍在发声」，仍必须允许再次尝试 stop。
 */
export class FeedbackTracker {
  private state: FeedbackState = FeedbackState.IDLE
  private requestId: string = ''

  getState(): FeedbackState {
    return this.state
  }

  getRequestId(): string {
    return this.requestId
  }

  /** 处于「已请求 / 播放中」的活跃状态（允许开始新请求的判据仍是 !isBusy()） */
  isBusy(): boolean {
    return this.state === FeedbackState.REQUESTED || this.state === FeedbackState.PLAYING
  }

  isStopping(): boolean {
    return this.state === FeedbackState.STOPPING
  }

  /** 是否仍有可能在发声 / 需要继续尝试停止（含各未确认状态） */
  mayBeActive(): boolean {
    return this.state === FeedbackState.REQUESTED || this.state === FeedbackState.PLAYING ||
      this.state === FeedbackState.STOPPING || this.state === FeedbackState.UNCONFIRMED ||
      this.state === FeedbackState.STOP_UNCONFIRMED
  }

  /** 发起新请求；上一次请求仍处于「已请求/播放中」时返回 false */
  begin(requestId: string): boolean {
    if (this.isBusy()) {
      return false
    }
    this.requestId = requestId
    this.state = FeedbackState.REQUESTED
    return true
  }

  onStart(requestId: string): boolean {
    if (requestId !== this.requestId || this.state !== FeedbackState.REQUESTED) {
      return false
    }
    this.state = FeedbackState.PLAYING
    return true
  }

  /** 播报结束（type=1）：无论当前是活跃、停止中还是未确认，都是真实终态证据 */
  onComplete(requestId: string): boolean {
    if (requestId !== this.requestId || !this.mayBeActive()) {
      return false
    }
    this.state = FeedbackState.COMPLETED
    return true
  }

  /** 停止回执：活跃/停止中/未确认状态都收敛到 STOPPED */
  onStop(requestId: string): boolean {
    // 真实停止回执是最终证据：即使此前已进入 FAILED（例如停止超时后先收到错误回调），
    // 同请求的 onStop 仍应把状态收敛到 STOPPED。
    if (requestId !== this.requestId || (!this.mayBeActive() && this.state !== FeedbackState.FAILED)) {
      return false
    }
    this.state = FeedbackState.STOPPED
    return true
  }

  /** 物理通道确认停止（可能对应旧请求），收敛当前停止中/未确认逻辑状态 */
  markStoppedByExternal(): boolean {
    if (!this.isStopping() && this.state !== FeedbackState.UNCONFIRMED &&
      this.state !== FeedbackState.STOP_UNCONFIRMED) {
      return false
    }
    this.state = FeedbackState.STOPPED
    return true
  }

  onError(requestId: string): boolean {
    if (requestId !== this.requestId || !this.mayBeActive()) {
      return false
    }
    // 停止中收到错误：错误不证明硬件已停止，只能进入“停止未确认”
    if (this.state === FeedbackState.STOPPING) {
      this.state = FeedbackState.STOP_UNCONFIRMED
    } else {
      this.state = FeedbackState.FAILED
    }
    return true
  }

  /** 物理通道报错（可能对应旧请求），收敛当前停止中/未确认逻辑状态 */
  failByExternal(): boolean {
    if (!this.isStopping() && this.state !== FeedbackState.UNCONFIRMED &&
      this.state !== FeedbackState.STOP_UNCONFIRMED) {
      return false
    }
    this.state = this.isStopping() ? FeedbackState.STOP_UNCONFIRMED : FeedbackState.FAILED
    return true
  }

  /** 发出取消/停止请求：活跃或未确认状态 → STOPPING（等待回执或超时） */
  cancel(): void {
    if (this.mayBeActive()) {
      this.state = FeedbackState.STOPPING
    }
  }

  /** 确认物理通道没有可能正在播放的请求时的取消：直接 STOPPED */
  confirmStopped(): boolean {
    if (this.state !== FeedbackState.STOPPING) {
      return false
    }
    this.state = FeedbackState.STOPPED
    return true
  }

  /** 引擎 stop() 抛错：硬件是否已停未知 */
  markStopUnconfirmed(): boolean {
    if (this.state !== FeedbackState.STOPPING) {
      return false
    }
    this.state = FeedbackState.STOP_UNCONFIRMED
    return true
  }

  /** 看门狗：当前请求长时间没有任何终态回调 */
  markUnconfirmed(requestId: string): boolean {
    if (requestId !== this.requestId || !this.isBusy()) {
      return false
    }
    this.state = FeedbackState.UNCONFIRMED
    return true
  }

  reset(): void {
    this.state = FeedbackState.IDLE
    this.requestId = ''
  }
}

export class FeedbackLabels {
  static get(state: FeedbackState): string {
    switch (state) {
      case FeedbackState.REQUESTED: return '已请求'
      case FeedbackState.PLAYING: return '播放中'
      case FeedbackState.STOPPING: return '停止中'
      case FeedbackState.COMPLETED: return '已完成'
      case FeedbackState.STOPPED: return '已停止'
      case FeedbackState.STOP_UNCONFIRMED: return '停止未确认'
      case FeedbackState.UNCONFIRMED: return '状态未确认'
      case FeedbackState.FAILED: return '失败'
      case FeedbackState.IDLE: return '未启用'
      default: return '未启用'
    }
  }
}
