import { image } from '@kit.ImageKit'
import { RuleEngine } from './RuleEngine'
import { SceneClassifier } from './SceneClassifier'
import { ImageFeatures, DetectionResult } from '../model/DetectionResult'

/**
 * AI引擎统一接口 — 规则引擎(当前) + MindSpore Lite(预留)
 */
export class AiEngineService {
  private classifier: SceneClassifier = new SceneClassifier()

  detect(pixelMap: image.PixelMap): DetectionResult {
    const features: ImageFeatures = RuleEngine.extractFeatures(pixelMap)
    return this.classifier.classify(features)
  }

  reset(): void {
    this.classifier.reset()
  }
}
