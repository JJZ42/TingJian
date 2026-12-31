import { image } from '@kit.ImageKit'
import { DetectionResult, ImageFeatures } from '../model/DetectionResult'
import { SceneEngine } from './SceneEngine'
import { RuleEngine } from './RuleEngine'
import { SceneClassifier } from './SceneClassifier'
import { ResultDedup } from './ResultDedup'

const ENGINE_ID: string = 'rule-v1'
const READ_FAILED_REASON: string = '图片数据读取失败，请重新选择图片'

/**
 * 规则引擎实现：像素特征 → 规则分类 → 反馈去重。
 * 这是当前默认引擎，保留作后续模型引擎的对照基线。
 */
export class RuleSceneEngine implements SceneEngine {
  readonly id: string = ENGINE_ID
  private classifier: SceneClassifier = new SceneClassifier()
  private dedup: ResultDedup = new ResultDedup()

  async analyze(pixelMap: image.PixelMap): Promise<DetectionResult> {
    let result: DetectionResult = DetectionResult.failed(READ_FAILED_REASON)
    try {
      const features: ImageFeatures = RuleEngine.extractFeatures(pixelMap)
      result = this.classifier.classify(features)
    } catch (e) {
      // 读取失败必须显式返回错误状态，不能把全零特征交给分类器
      result = DetectionResult.failed(READ_FAILED_REASON)
    }
    result.source = this.id
    return this.dedup.accept(result, result.timestamp)
  }

  reset(): void {
    this.dedup.reset()
  }
}
