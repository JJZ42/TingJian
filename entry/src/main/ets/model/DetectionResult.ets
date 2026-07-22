import { SceneType, DangerLevel } from './SceneType'

export class DetectionResult {
  sceneType: SceneType = SceneType.UNKNOWN
  dangerLevel: DangerLevel = DangerLevel.SAFE
  confidence: number = 0
  ttsText: string = ''
  shouldVibrate: boolean = false
  shouldWatchVibrate: boolean = false
  timestamp: number = 0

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
  lowerHalfBrightness: number = 0
  upperHalfBrightness: number = 0
}
