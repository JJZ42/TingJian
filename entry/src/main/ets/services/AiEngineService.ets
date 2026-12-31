import { image } from '@kit.ImageKit'
import { DetectionResult } from '../model/DetectionResult'
import { SceneEngine } from './SceneEngine'
import { RuleSceneEngine } from './RuleSceneEngine'

/**
 * 场景识别门面：页面只依赖本服务，具体实现由 SceneEngine 提供。
 * 默认使用规则引擎；接入模型引擎时实现 SceneEngine，再通过 setEngine 切换。
 */
export class AiEngineService {
  private engine: SceneEngine = new RuleSceneEngine()

  detect(pixelMap: image.PixelMap): Promise<DetectionResult> {
    return this.engine.analyze(pixelMap)
  }

  setEngine(engine: SceneEngine): void {
    this.engine = engine
  }

  currentEngineId(): string {
    return this.engine.id
  }

  reset(): void {
    this.engine.reset()
  }
}
