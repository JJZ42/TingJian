import { DetectionResult } from '../model/DetectionResult'

/**
 * 反馈去重 / 冷却调度：
 * - 事件键 = 状态 + 场景 + 危险等级；
 * - 同一事件在冷却窗口内只提示一次，窗口内的后续结果返回静默副本；
 * - 场景或风险等级变化即视为新事件，立即提示（风险升级可以打断冷却）。
 * 与分类器分离，便于用显式时间戳做单元测试。
 */
export class ResultDedup {
  private windowMs: number = 2000
  private lastKey: string = ''
  private lastNotifiedAt: number = 0
  private suppressedCount: number = 0

  constructor(windowMs: number = 2000) {
    this.windowMs = windowMs
  }

  accept(result: DetectionResult, nowMs: number): DetectionResult {
    const key: string = ResultDedup.eventKey(result)
    if (key === this.lastKey && nowMs - this.lastNotifiedAt < this.windowMs) {
      this.suppressedCount++
      return result.silentCopy()
    }
    this.lastKey = key
    this.lastNotifiedAt = nowMs
    this.suppressedCount = 0
    return result
  }

  getSuppressedCount(): number {
    return this.suppressedCount
  }

  reset(): void {
    this.lastKey = ''
    this.lastNotifiedAt = 0
    this.suppressedCount = 0
  }

  private static eventKey(result: DetectionResult): string {
    return `${result.status}|${result.sceneType}|${result.dangerLevel}`
  }
}
