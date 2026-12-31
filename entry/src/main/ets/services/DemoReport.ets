import { DetectionResult, ResultStatus } from '../model/DetectionResult'
import { SceneType, SceneLabels } from '../model/SceneType'

/** 一条 Demo 对照记录：期望场景 vs 实际结果 */
export class DemoEntry {
  index: number = 0
  expected: SceneType = SceneType.UNKNOWN
  expectedLabel: string = ''
  actualScene: SceneType = SceneType.UNKNOWN
  actualLabel: string = ''
  status: ResultStatus = ResultStatus.OK
  matched: boolean = false
}

/**
 * Demo 对照统计：记录每张内置测试图的期望与实际结果，
 * 分开统计处理张数、命中张数、实际给出的不同场景数；
 * 拒判 / 失败不算命中，也不会被算进「识别出的类别」。
 */
export class DemoReport {
  private entries: DemoEntry[] = []

  record(index: number, expected: SceneType, result: DetectionResult): DemoEntry {
    const entry: DemoEntry = new DemoEntry()
    entry.index = index
    entry.expected = expected
    entry.expectedLabel = SceneLabels.get(expected)
    entry.actualScene = result.sceneType
    entry.status = result.status
    entry.matched = result.status === ResultStatus.OK && result.sceneType === expected
    if (result.status === ResultStatus.OK) {
      entry.actualLabel = SceneLabels.get(result.sceneType)
    } else if (result.status === ResultStatus.FAILED) {
      entry.actualLabel = '识别失败'
    } else {
      entry.actualLabel = '证据不足'
    }
    this.entries.push(entry)
    return entry
  }

  items(): DemoEntry[] {
    return this.entries
  }

  total(): number {
    return this.entries.length
  }

  matchedCount(): number {
    let count: number = 0
    for (let i: number = 0; i < this.entries.length; i++) {
      if (this.entries[i].matched) {
        count++
      }
    }
    return count
  }

  /** 实际返回 OK 的不同场景数（拒判 / 失败不计） */
  distinctSceneCount(): number {
    const seen: SceneType[] = []
    for (let i: number = 0; i < this.entries.length; i++) {
      const entry: DemoEntry = this.entries[i]
      if (entry.status === ResultStatus.OK && seen.indexOf(entry.actualScene) < 0) {
        seen.push(entry.actualScene)
      }
    }
    return seen.length
  }

  summary(): string {
    return `共处理 ${this.total()} 张，命中 ${this.matchedCount()}/${this.total()} 张，实测 ${this.distinctSceneCount()} 类场景`
  }

  reportText(): string {
    const lines: string[] = []
    for (let i: number = 0; i < this.entries.length; i++) {
      const entry: DemoEntry = this.entries[i]
      const mark: string = entry.matched ? '✅ 命中' : '❌ 未命中'
      lines.push(`${entry.index + 1}. 期望「${entry.expectedLabel}」→ 实测「${entry.actualLabel}」 ${mark}`)
    }
    return lines.join('\n')
  }

  reset(): void {
    this.entries = []
  }
}
