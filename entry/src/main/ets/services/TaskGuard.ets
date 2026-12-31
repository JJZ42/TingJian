/**
 * 单飞任务守卫：同一时间只允许一个识别任务（相册或 Demo）。
 * 每次开始/取消都会推进内部序号；异步回调只有在令牌仍等于当前序号时才允许写 UI，
 * 从而让「重置 / 取消」立刻让所有在途任务失效，旧任务无法回写界面。
 */
export class TaskGuard {
  private seq: number = 0
  private busy: boolean = false

  /** 尝试开始新任务；已有任务在跑时返回 -1，调用方应直接忽略 */
  tryBegin(): number {
    if (this.busy) {
      return -1
    }
    this.seq++
    this.busy = true
    return this.seq
  }

  /** 令牌是否仍属于当前正在执行的任务 */
  isActive(token: number): boolean {
    return this.busy && token >= 0 && token === this.seq
  }

  /** 令牌是否仍是最新令牌（任务已正常结束但未被取消/覆盖时为 true，用于反馈回调） */
  isCurrent(token: number): boolean {
    return token >= 0 && token === this.seq
  }

  /** 正常结束：只有当前令牌能结束任务 */
  finish(token: number): void {
    if (token === this.seq) {
      this.busy = false
    }
  }

  /** 取消当前任务 / 重置：任何旧令牌立即失效 */
  cancel(): void {
    this.seq++
    this.busy = false
  }

  isBusy(): boolean {
    return this.busy
  }
}
