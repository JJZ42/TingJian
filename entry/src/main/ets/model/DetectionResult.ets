import { SceneType, DangerLevel } from './SceneType'

/**
 * 识别结论状态。
 * OK           有足够图像证据给出场景提示（仍是图像提示，不是通行判断）
 * INSUFFICIENT 证据不足，拒绝给出场景（过暗 / 过曝 / 纯色 / 未命中任何规则）
 * FAILED       图片读取或引擎处理失败
 */
export enum ResultStatus {
  OK = 'ok',
  INSUFFICIENT = 'insufficient',
  FAILED = 'failed'
}

export class DetectionResult {
  sceneType: SceneType = SceneType.UNKNOWN
  dangerLevel: DangerLevel = DangerLevel.UNKNOWN
  status: ResultStatus = ResultStatus.OK
  confidence: number = 0
  ttsText: string = ''
  reason: string = ''        // 拒判或失败原因；OK 时为空
  source: string = ''        // 产出该结果的引擎标识
  shouldVibrate: boolean = false
  shouldWatchVibrate: boolean = false
  timestamp: number = 0
  debugInfo: string = ''

  constructor(
    sceneType: SceneType = SceneType.UNKNOWN,
    dangerLevel: DangerLevel = DangerLevel.UNKNOWN,
    confidence: number = 0,
    ttsText: string = ''
  ) {
    this.sceneType = sceneType
    this.dangerLevel = dangerLevel
    this.confidence = confidence
    this.ttsText = ttsText
    this.timestamp = Date.now()
    this.shouldVibrate = dangerLevel >= DangerLevel.WARNING
    this.shouldWatchVibrate = dangerLevel >= DangerLevel.DANGER
  }

  /** 引擎/读取失败：没有可用结论，不做任何场景或风险推断 */
  static failed(reason: string): DetectionResult {
    const result: DetectionResult = new DetectionResult(SceneType.UNKNOWN, DangerLevel.UNKNOWN, 0, '')
    result.status = ResultStatus.FAILED
    result.reason = reason
    return result
  }

  /** 证据不足：拒判，不猜场景，不震动 */
  static insufficient(reason: string, ttsText: string): DetectionResult {
    const result: DetectionResult = new DetectionResult(SceneType.UNKNOWN, DangerLevel.UNKNOWN, 0, ttsText)
    result.status = ResultStatus.INSUFFICIENT
    result.reason = reason
    return result
  }

  /** 生成静默副本：保留判定信息，只关闭语音提示与振动 */
  silentCopy(): DetectionResult {
    const silent: DetectionResult = new DetectionResult(this.sceneType, this.dangerLevel, this.confidence, '')
    silent.status = this.status
    silent.reason = this.reason
    silent.source = this.source
    silent.debugInfo = this.debugInfo
    silent.timestamp = this.timestamp
    silent.shouldVibrate = false
    silent.shouldWatchVibrate = false
    return silent
  }
}

export class ImageFeatures {
  meanBrightness: number = 0
  brightnessVariance: number = 0
  edgeDensity: number = 0
  skinRatio: number = 0
  redMean: number = 0
  greenMean: number = 0
  blueMean: number = 0
  darkRatio: number = 0              // 暗像素占比 (亮度<50)
  topThirdBrightness: number = 0     // 上1/3段平均亮度
  midThirdBrightness: number = 0     // 中1/3段平均亮度
  botThirdBrightness: number = 0     // 下1/3段平均亮度
  topThirdRedRatio: number = 0       // 上1/3段红色像素占比(红绿灯核心)
  botThirdEdgeDensity: number = 0    // 下1/3段边缘密度(楼梯/障碍物)
  horizontalEdgeRatio: number = 0    // 水平边缘占比(dy>dx,楼梯水平条纹)
}
