import { SceneType, DangerLevel } from './SceneType'

export class DetectionResult {
  sceneType: SceneType = SceneType.UNKNOWN
  dangerLevel: DangerLevel = DangerLevel.SAFE
  confidence: number = 0
  ttsText: string = ''
  shouldVibrate: boolean = false
  shouldWatchVibrate: boolean = false
  timestamp: number = 0
  debugInfo: string = ''

  constructor(
    sceneType: SceneType = SceneType.UNKNOWN,
    dangerLevel: DangerLevel = DangerLevel.SAFE,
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
