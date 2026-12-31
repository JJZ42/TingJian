import { SceneType, DangerLevel, SceneDefaultDanger, SceneLabels, DangerLabels } from '../model/SceneType'
import { ImageFeatures, DetectionResult, ResultStatus } from '../model/DetectionResult'

/** 低信息门控：纯色 / 过暗 / 过曝画面的亮度标准差与边缘密度都接近 0 */
const MIN_BRIGHTNESS_VARIANCE: number = 1.0
const MIN_EDGE_DENSITY: number = 0.001
/** 决策裕度：条件与阈值的相对距离小于该值时视为证据不稳 */
const DECISION_MARGIN: number = 0.10

/**
 * 场景分类器 —— 纯判定：输入特征，输出结论，不保留跨帧状态。
 *
 * 规则树阈值来自 5 张 Demo 合成图 + 4 张真实照片的实测数据，
 * 只用于原型演示，尚未在独立数据上验证准确率。
 * 为避免阈值过拟合：所有比较还要求「离阈值至少 10% 的相对裕度」（DECISION_MARGIN），
 * 贴边条件不算命中；整棵规则树都不稳时按证据不足拒判，而不是硬选一个场景。
 *
 * 输出约定：
 * - 命中规则 → ResultStatus.OK；
 * - 画面缺信息或未命中任何规则 → INSUFFICIENT + DangerLevel.UNKNOWN（未评估），不回退成 SAFE；
 * - 文案只陈述「图片中可能包含…」，不再给出「可以安全通行 / 请绕行 / 请立即停止」等行动指令。
 *
 * Demo实测 (768px 解码，边缘特征为 256 规范网格的块平均口径，edge_thr=18)：
 *   SIDEWALK:    tB=155 mB=198 bB=178 ed≈0.007–0.011 bv=24  dr=0.00 drop=-0.15 sp=43
 *   TRAFFIC:     tB=187 mB=113 bB=102 ed≈0.012–0.020 bv=47  dr=0.00 drop= 0.46 sp=85
 *   STAIRS:      tB=196 mB=127 bB=58  ed≈0.027–0.031 bv=72  dr=0.26 drop= 0.70 sp=138
 *   OBSTACLE:    tB=126 mB=126 bB=126 ed=0.227 bv=64  dr≈0.28–0.33 drop=-0.00 sp=0
 *   VEHICLE:     tB=80  mB=46  bB=76  ed=0.030 bv=36  dr=0.38 drop= 0.05 sp=34
 *
 * 真实照片实测（模拟器相册，规范化口径）:
 *   夜间红灯:     tB=49  mB=71  bB=141 ed=0.261 bv=63  dr=0.37 drop=-1.88 sp=92
 *   人行道+树:    tB=121 mB=102 bB=149 ed=0.252 bv=57  dr=0.10 drop=-0.23 sp=48
 *   真实障碍物:    tB=114 mB=134 bB=142 ed=0.352 bv=52  dr=0.12 drop=-0.25 sp=28
 *   真实楼梯:     tB=128 mB=128 bB=133 ed=0.037 bv=43  dr=0.02 drop=-0.04 sp=5
 */
export class SceneClassifier {
  classify(feats: ImageFeatures): DetectionResult {
    // 0. 低信息门控：纯色 / 极暗 / 过曝画面直接拒判，不进入决策树
    if (feats.brightnessVariance < MIN_BRIGHTNESS_VARIANCE &&
      feats.edgeDensity < MIN_EDGE_DENSITY) {
      return this.insufficient('画面缺少可用特征，可能是过暗、过曝或纯色画面', feats)
    }
    // 0b. 大面积白底界面 / 过曝门控：整体极亮且几乎无暗部，不作为道路场景证据。
    // 应用首页/结果页截图实测 mean≈222–225、darkRatio≈0.08；正常户外人行道
    // mean≈124–177，可区分。偏亮的真实照片按「证据不足」保守拒判。
    if (feats.meanBrightness > 210 && feats.darkRatio < 0.12) {
      return this.insufficient('画面整体过亮或呈大面积浅色界面，无法判断真实场景', feats)
    }

    const mb: number = feats.meanBrightness
    const ed: number = feats.edgeDensity
    const bv: number = feats.brightnessVariance
    const tB: number = feats.topThirdBrightness
    const mB: number = feats.midThirdBrightness
    const bB: number = feats.botThirdBrightness
    const bed: number = feats.botThirdEdgeDensity
    const dr: number = feats.darkRatio

    let botDrop: number = 0
    if (tB > 10) botDrop = (tB - bB) / tB
    const spread: number = Math.max(Math.abs(tB - mB), Math.abs(mB - bB), Math.abs(tB - bB))

    let sceneType: SceneType = SceneType.UNKNOWN
    let confidence: number = 0

    // 1a. 高边缘且集中于下半部 → 障碍物（规范网格下 Demo ed≈0.227 bed≈0.221）
    if (this.above(ed, 0.18) && this.above(bed, 0.18)) {
      sceneType = SceneType.OBSTACLE
      confidence = Math.min(0.9, ed * 1.5 + 0.3)
    }
    // 1b. 高边缘且三段均匀 → 障碍物备用（防止设备解码/缩放差异导致UNKNOWN）
    else if (this.above(ed, 0.15) && this.below(spread, 30)) {
      sceneType = SceneType.OBSTACLE
      confidence = Math.min(0.85, ed + 0.3)
    }
    // 1c. 三段完美一致+有纹理 → 障碍物（只有障碍物样图 sp=0，其他 sp≥5）
    else if (this.above(ed, 0.10) && this.below(spread, 5) && this.above(bv, 50)) {
      sceneType = SceneType.OBSTACLE
      confidence = Math.min(0.8, bv / 80 + 0.2)
    }
    // 2. 高暗比 + 中段极暗 → 车辆（Demo dr=0.38, mB=46）
    else if (this.above(dr, 0.30) && this.below(mB, 60)) {
      sceneType = SceneType.VEHICLE
      confidence = Math.min(0.85, dr * 1.5 + 0.2)
    }
    // 3. 夜间红绿灯: 下方显著亮于上方（真实 drop=-1.88, 障碍物/人行道 drop > -0.3）
    else if (this.below(botDrop, -0.5) && this.above(bv, 40) && this.above(spread, 60)) {
      sceneType = SceneType.TRAFFIC_LIGHT
      confidence = Math.min(0.85, Math.abs(botDrop) * 0.3 + 0.3)
    }
    // 4a. 强自上而下渐变 → 楼梯（Demo drop=0.70, bv=72, sp=138）
    else if (this.above(botDrop, 0.45) && this.above(bv, 50) && this.above(spread, 80)) {
      sceneType = SceneType.STAIRS
      confidence = Math.min(0.85, botDrop + 0.1)
    }
    // 4b. 平面纹理: 有方差但极低边缘 → 楼梯（真实照片 bv=43, ed=0.037, sp=5；
    // 阈值取 38 以让 bv=43 在 10% 裕度门控下仍能通过）
    else if (this.above(bv, 38) && this.below(ed, 0.05) && this.below(dr, 0.1) && this.below(spread, 15)) {
      sceneType = SceneType.STAIRS
      confidence = Math.min(0.75, bv / 80 + 0.2)
    }
    // 5. 白天红绿灯: 上段极亮+平滑+大跨度（Demo tB=187, ed=0.017, sp=85）
    else if (this.above(botDrop, 0.25) && this.above(tB, 150) && this.below(ed, 0.05) &&
      this.above(spread, 60)) {
      sceneType = SceneType.TRAFFIC_LIGHT
      confidence = Math.min(0.85, botDrop + 0.2)
    }
    // 6. 极致平滑+亮 → 人行道（Demo ed=0.007, bv=24, dr=0）
    else if (this.below(ed, 0.04) && this.below(bv, 40) && this.below(dr, 0.15)) {
      sceneType = SceneType.SIDEWALK
      confidence = Math.min(0.85, 0.95 - ed * 10)
    }
    // 7. 户外场景: 不暗+中等跨度+有纹理 → 人行道（真实 dr=0.10, sp=48, bv=57）
    // 必须同时有足够边缘密度：纯白界面+少量文字线条的截图 ed≈0.074，不能当人行道
    else if (this.below(dr, 0.15) && this.below(spread, 60) && this.above(bv, 30) &&
      this.above(ed, 0.08)) {
      sceneType = SceneType.SIDEWALK
      confidence = 0.55
    }
    // 8. 没有任何规则命中 → 证据不足，拒判
    else {
      return this.insufficient('画面特征未命中任何已知场景', feats)
    }

    let dangerLevel: DangerLevel = SceneDefaultDanger.get(sceneType)
    dangerLevel = this.adjustDangerLevel(dangerLevel, feats)

    const result: DetectionResult = new DetectionResult(
      sceneType, dangerLevel, confidence, this.generateTtsText(sceneType, dangerLevel)
    )
    result.status = ResultStatus.OK
    result.debugInfo = this.debugString(feats)
    return result
  }

  private insufficient(reason: string, feats: ImageFeatures): DetectionResult {
    const ttsText: string = `证据不足：${reason}。请换一张更清晰、光线更合适的图片重试`
    const result: DetectionResult = DetectionResult.insufficient(reason, ttsText)
    result.debugInfo = this.debugString(feats)
    return result
  }

  /** value 必须高于阈值，且相对阈值至少留出 DECISION_MARGIN 的裕度 */
  private above(value: number, threshold: number): boolean {
    return value > threshold && (value - threshold) >= DECISION_MARGIN * Math.abs(threshold)
  }

  /** value 必须低于阈值，且相对阈值至少留出 DECISION_MARGIN 的裕度 */
  private below(value: number, threshold: number): boolean {
    return value < threshold && (threshold - value) >= DECISION_MARGIN * Math.abs(threshold)
  }

  private adjustDangerLevel(baseLevel: DangerLevel, feats: ImageFeatures): DangerLevel {
    let level: DangerLevel = baseLevel
    if (feats.edgeDensity > 0.3) level = Math.min(DangerLevel.DANGER, level + 1) as DangerLevel
    if (feats.meanBrightness < 35) level = Math.min(DangerLevel.DANGER, level + 1) as DangerLevel
    return level
  }

  /** 只做图像提示描述：不判断当前方位、不判断通行条件、不下行动指令 */
  private generateTtsText(sceneType: SceneType, dangerLevel: DangerLevel): string {
    const sceneName: string = SceneLabels.get(sceneType)
    const levelName: string = DangerLabels.get(dangerLevel)
    return `图片中可能包含${sceneName}，规则匹配结果为${levelName}。这是静态图片提示，不代表通行建议。`
  }

  private debugString(feats: ImageFeatures): string {
    const tB: number = feats.topThirdBrightness
    const mB: number = feats.midThirdBrightness
    const bB: number = feats.botThirdBrightness
    let botDrop: number = 0
    if (tB > 10) botDrop = (tB - bB) / tB
    const spread: number = Math.max(Math.abs(tB - mB), Math.abs(mB - bB), Math.abs(tB - bB))
    return `[tB=${tB.toFixed(0)} mB=${mB.toFixed(0)} bB=${bB.toFixed(0)} ed=${feats.edgeDensity.toFixed(3)} bv=${feats.brightnessVariance.toFixed(0)} bed=${feats.botThirdEdgeDensity.toFixed(3)} dr=${feats.darkRatio.toFixed(2)} drop=${botDrop.toFixed(2)} sp=${spread.toFixed(0)}]`
  }
}
