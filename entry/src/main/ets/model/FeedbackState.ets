/** 语音反馈通道状态 */
export enum FeedbackState {
  IDLE = 'idle',
  REQUESTED = 'requested',
  PLAYING = 'playing',
  COMPLETED = 'completed',
  STOPPED = 'stopped',
  FAILED = 'failed'
}

/**
 * 反馈通道状态机：把「是否真的播完 / 是否失败 / 是否被停止」变成显式状态，
 * 并且只接受当前请求的回调，避免旧请求的迟到回调污染新状态。
 * 纯逻辑，不依赖任何鸿蒙 API，可直接离线单测。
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

  isBusy(): boolean {
    return this.state === FeedbackState.REQUESTED || this.state === FeedbackState.PLAYING
  }

  /** 发起新请求；上一次请求仍处于请求中或播放中时返回 false */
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
    if (requestId !== this.requestId || !this.isBusy()) {
      return false
    }
    this.state = FeedbackState.COMPLETED
    return true
  }

  onStop(requestId: string): boolean {
    if (requestId !== this.requestId || !this.isBusy()) {
      return false
    }
    this.state = FeedbackState.STOPPED
    return true
  }

  onError(requestId: string): boolean {
    if (requestId !== this.requestId || !this.isBusy()) {
      return false
    }
    this.state = FeedbackState.FAILED
    return true
  }

  /** 主动停止：立即进入 STOPPED，迟到的回调不再改变状态 */
  cancel(): void {
    if (this.isBusy()) {
      this.state = FeedbackState.STOPPED
    }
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
      case FeedbackState.COMPLETED: return '已完成'
      case FeedbackState.STOPPED: return '已停止'
      case FeedbackState.FAILED: return '失败'
      case FeedbackState.IDLE: return '未启用'
      default: return '未启用'
    }
  }
}
