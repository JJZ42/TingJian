import { SceneType, DangerLevel, SceneDefaultDanger, SceneLabels, DangerLabels } from '../model/SceneType'
import { ImageFeatures, DetectionResult } from '../model/DetectionResult'

/**
 * 场景分类器 — 特征→场景类型 + 危险分级 + 语义去重
 *
 * 规则顺序按特征优先级排列，而非阈值大小：
 *   红绿灯 → 楼梯 → 障碍物 → 车辆 → 人行道 → 未知
 */
export class SceneClassifier {
  private lastResult: DetectionResult | null = null
  private dedupWindow: number = 2000
  private sameResultCount: number = 0
  private stableThreshold: number = 2

  classify(features: ImageFeatures): DetectionResult {
    let sceneType: SceneType = SceneType.UNKNOWN
    let confidence: number = 0

    const mb = features.meanBrightness
    const ed = features.edgeDensity
    const rm = features.redMean
    const gm = features.greenMean
    const bm = features.blueMean

    // 规则1: 红色信号 → 红绿灯（放最前，红光是强特征不应被障碍物吞掉）
    if (rm > bm * 1.2 && rm > 130 && features.upperHalfBrightness > 80) {
      sceneType = SceneType.TRAFFIC_LIGHT
      confidence = Math.min(0.9, (rm - bm) / 120)
    }
    // 规则2: 高边缘 + 下半暗 → 楼梯
    else if (ed > 0.25 && features.lowerHalfBrightness < features.upperHalfBrightness * 0.7) {
      sceneType = SceneType.STAIRS
      confidence = Math.min(0.9, ed * 2)
    }
    // 规则3: 高边缘 + 高方差 → 障碍物
    else if (ed > 0.18 && features.brightnessVariance > 50) {
      sceneType = SceneType.OBSTACLE
      confidence = Math.min(0.85, ed * 1.5)
    }
    // 规则4: 极暗 + 有边缘 → 车辆
    else if (mb < 80 && ed > 0.1) {
      sceneType = SceneType.VEHICLE
      confidence = Math.min(0.8, 1 - mb / 200)
    }
    // 规则5: 肤色 或 亮+平滑 → 人行道
    else if (features.skinRatio > 0.03 ||
      (mb > 90 && ed < 0.18)) {
      sceneType = SceneType.SIDEWALK
      confidence = ed < 0.12 ? 0.85 : 0.65
    }
    // 兜底
    else {
      sceneType = SceneType.UNKNOWN
      confidence = 0.5
    }

    let dangerLevel: DangerLevel = SceneDefaultDanger.get(sceneType)
    dangerLevel = this.adjustDangerLevel(dangerLevel, features)

    const ttsText: string = this.generateTtsText(sceneType, dangerLevel)
    const result: DetectionResult = new DetectionResult(sceneType, dangerLevel, confidence, ttsText)
    return this.deduplicate(result)
  }

  private adjustDangerLevel(baseLevel: DangerLevel, features: ImageFeatures): DangerLevel {
    let level: DangerLevel = baseLevel
    if (features.edgeDensity > 0.4) {
      level = Math.min(DangerLevel.DANGER, level + 1) as DangerLevel
    }
    if (features.meanBrightness < 40) {
      level = Math.min(DangerLevel.DANGER, level + 1) as DangerLevel
    }
    return level
  }

  private generateTtsText(sceneType: SceneType, dangerLevel: DangerLevel): string {
    const sceneName: string = SceneLabels.get(sceneType)
    if (sceneType === SceneType.UNKNOWN) {
      return '无法识别当前场景，请保持手机稳定'
    }
    switch (dangerLevel) {
      case DangerLevel.SAFE:
        return `前方为${sceneName}，可以安全通行`
      case DangerLevel.CAUTION:
        return `请注意，前方是${sceneName}，请谨慎通过`
      case DangerLevel.WARNING:
        return `警告！前方有${sceneName}，请小心绕行`
      case DangerLevel.DANGER:
        return `危险！前方是${sceneName}，请立即停止`
      default:
        return `前方${sceneName}`
    }
  }

  private deduplicate(result: DetectionResult): DetectionResult {
    if (this.lastResult === null) {
      this.lastResult = result
      this.sameResultCount = 1
      return result
    }

    const timeDiff: number = result.timestamp - this.lastResult.timestamp

    if (result.sceneType === this.lastResult.sceneType) {
      if (timeDiff < this.dedupWindow) {
        this.sameResultCount++
        if (this.sameResultCount >= this.stableThreshold) {
          this.lastResult = result
          return result
        }
        const silent: DetectionResult = new DetectionResult(
          result.sceneType, result.dangerLevel, result.confidence, ''
        )
        silent.shouldVibrate = false
        silent.shouldWatchVibrate = false
        return silent
      }
    }

    this.lastResult = result
    this.sameResultCount = 1
    return result
  }

  reset(): void {
    this.lastResult = null
    this.sameResultCount = 0
  }
}
