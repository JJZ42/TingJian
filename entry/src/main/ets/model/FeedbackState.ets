/** 语音反馈通道状态 */
export enum FeedbackState {
  IDLE = 'idle',
  REQUESTED = 'requested',
  PLAYING = 'playing',
  STOPPING = 'stopping',                  // 已请求停止，等待引擎停止回执
  COMPLETED = 'completed',
  STOPPED = 'stopped',
  STOP_UNCONFIRMED = 'stop_unconfirmed',  // 请求停止失败，硬件是否已停未知
  UNCONFIRMED = 'unconfirmed',            // 超时未收到终态回调，是否播完/失败未知
  FAILED = 'failed'
}

/**
 * 反馈通道状态机：把「是否真的播完 / 是否被停止 / 是否失败 / 状态是否可信」变成显式状态，
 * 并且只接受当前请求的回调，避免旧请求的迟到回调污染新状态。
 * 纯逻辑，不依赖任何鸿蒙 API，可直接离线单测。
 *
 * 重要语义：cancel() 只表示「取消请求已生效」（进入 STOPPING），
 * 只有收到引擎 onStop 回执（或确认请求从未提交给引擎）才是 STOPPED。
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

  /** 是否处于「已请求 / 播放中」的活跃状态 */
  isBusy(): boolean {
    return this.state === FeedbackState.REQUESTED || this.state === FeedbackState.PLAYING
  }

  isStopping(): boolean {
    return this.state === FeedbackState.STOPPING
  }

  /** 发起新请求；上一次请求仍处于请求中或播放中时返回 false；停止中/已结束允许新请求 */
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

  onComplete(requestId: string): boolean {
    if (requestId !== this.requestId) {
      return false
    }
    if (!this.isBusy() && this.state !== FeedbackState.UNCONFIRMED) {
      return false
    }
    this.state = FeedbackState.COMPLETED
    return true
  }

  /** 正常播放中被停止，或停止回执到达（STOPPING → STOPPED） */
  onStop(requestId: string): boolean {
    if (requestId !== this.requestId) {
      return false
    }
    if (!this.isBusy() && this.state !== FeedbackState.STOPPING &&
      this.state !== FeedbackState.STOP_UNCONFIRMED && this.state !== FeedbackState.UNCONFIRMED) {
      return false
    }
    this.state = FeedbackState.STOPPED
    return true
  }

  onError(requestId: string): boolean {
    if (requestId !== this.requestId) {
      return false
    }
    if (!this.isBusy() && this.state !== FeedbackState.UNCONFIRMED) {
      return false
    }
    this.state = FeedbackState.FAILED
    return true
  }

  /** 发出取消请求：先进入 STOPPING，等待引擎回执或超时 */
  cancel(): void {
    if (this.isBusy()) {
      this.state = FeedbackState.STOPPING
    }
  }

  /** 请求尚未提交给引擎时的取消：无需等待回执，直接 STOPPED */
  confirmStopped(): boolean {
    if (this.state !== FeedbackState.STOPPING) {
      return false
    }
    this.state = FeedbackState.STOPPED
    return true
  }

  /** 引擎 stop() 抛错：硬件是否已停止未知 */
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
