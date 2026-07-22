import { SceneType, DangerLevel, SceneDefaultDanger, SceneLabels, DangerLabels } from '../model/SceneType'
import { ImageFeatures, DetectionResult } from '../model/DetectionResult'

/**
 * 场景分类器 — 特征→场景类型 + 危险分级 + 语义去重
 */
export class SceneClassifier {
  private lastResult: DetectionResult | null = null
  private dedupWindow: number = 2000
  private sameResultCount: number = 0
  private stableThreshold: number = 2

  classify(features: ImageFeatures): DetectionResult {
    let sceneType: SceneType = SceneType.UNKNOWN
    let confidence: number = 0

    if (features.edgeDensity > 0.25 &&
      features.lowerHalfBrightness < features.upperHalfBrightness * 0.7) {
      sceneType = SceneType.STAIRS
      confidence = Math.min(0.9, features.edgeDensity * 2)
    } else if (features.edgeDensity > 0.2 && features.brightnessVariance > 60) {
      sceneType = SceneType.OBSTACLE
      confidence = Math.min(0.85, features.edgeDensity * 1.5)
    } else if (features.redMean > features.blueMean * 1.3 &&
      features.redMean > 150 && features.upperHalfBrightness > 100) {
      sceneType = SceneType.TRAFFIC_LIGHT
      confidence = Math.min(0.9, (features.redMean - features.blueMean) / 100)
    } else if (features.skinRatio > 0.05 ||
      (features.meanBrightness > 100 && features.edgeDensity < 0.15)) {
      sceneType = SceneType.SIDEWALK
      confidence = features.edgeDensity < 0.1 ? 0.85 : 0.7
    } else if (features.meanBrightness < 80 && features.edgeDensity > 0.1) {
      sceneType = SceneType.VEHICLE
      confidence = Math.min(0.8, 1 - features.meanBrightness / 200)
    } else {
      if (features.meanBrightness > 120 && features.edgeDensity < 0.12) {
        sceneType = SceneType.SIDEWALK
        confidence = 0.75
      } else {
        sceneType = SceneType.UNKNOWN
        confidence = 0.5
      }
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
