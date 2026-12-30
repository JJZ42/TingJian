import { image } from '@kit.ImageKit'
import { DetectionResult } from '../model/DetectionResult'

/**
 * 可插拔场景识别引擎契约。
 * 后续接入端侧模型时实现同一接口并在 AiEngineService 切换即可，页面无需改动。
 * 实现方负责把读取/推理异常转换为 FAILED 结果，不把异常抛给页面。
 */
export interface SceneEngine {
  readonly id: string

  /** 分析一帧图像。允许异步实现，以容纳模型推理。 */
  analyze(pixelMap: image.PixelMap): Promise<DetectionResult>

  /** 清空引擎内部状态（去重冷却、跟踪缓存等） */
  reset(): void
}
