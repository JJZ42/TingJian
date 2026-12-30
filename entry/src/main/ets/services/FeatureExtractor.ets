import { ImageFeatures } from '../model/DetectionResult'

const SAMPLE_STEP: number = 2
const EDGE_BRIGHTNESS_DELTA: number = 18
const DARK_BRIGHTNESS: number = 50

/**
 * 纯像素特征提取（不依赖鸿蒙 API，可被本地单测/离线脚本直接运行）。
 * 输入：RGBA_8888 排列的像素缓冲（每像素 4 字节）与宽高。
 * 采样：x、y 均按 SAMPLE_STEP 步进；所有比例统一以「实际采样点数」为分母，
 *       修复了旧实现 ceil(w*h/4) 在奇数宽高下比例越界的问题。
 */
export class FeatureExtractor {
  static extract(px: Uint8Array, width: number, height: number): ImageFeatures {
    const feats: ImageFeatures = new ImageFeatures()
    if (width <= 0 || height <= 0) {
      throw new Error('invalid image size')
    }
    if (px.length < width * height * 4) {
      throw new Error('invalid RGBA buffer')
    }

    const w: number = width
    const h: number = height
    const step: number = SAMPLE_STEP
    const h1: number = Math.floor(h / 3)       // 上段结束行
    const h2: number = Math.floor(2 * h / 3)   // 中段结束行

    // 累加器
    let totalBri: number = 0
    let totalR: number = 0
    let totalG: number = 0
    let totalB: number = 0
    let topBri: number = 0
    let midBri: number = 0
    let botBri: number = 0
    let topCnt: number = 0
    let midCnt: number = 0
    let botCnt: number = 0
    let topRedCnt: number = 0
    let edgeCnt: number = 0
    let horiEdgeCnt: number = 0
    let botEdgeCnt: number = 0
    let botPixCnt: number = 0
    let darkCnt: number = 0
    let skinCnt: number = 0
    let sampledCnt: number = 0

    for (let y: number = 0; y < h; y += step) {
      for (let x: number = 0; x < w; x += step) {
        const off: number = (y * w + x) * 4
        const r: number = px[off]
        const g: number = px[off + 1]
        const b: number = px[off + 2]
        const bri: number = 0.299 * r + 0.587 * g + 0.114 * b
        sampledCnt++

        totalBri += bri
        totalR += r
        totalG += g
        totalB += b
        if (bri < DARK_BRIGHTNESS) darkCnt++

        // 三段分区
        if (y < h1) {
          topBri += bri
          topCnt++
          if (r > 150 && r > g + 40 && r > b + 40) topRedCnt++
        } else if (y < h2) {
          midBri += bri
          midCnt++
        } else {
          botBri += bri
          botCnt++
          botPixCnt++
        }

        // 边缘检测（与右侧、下方采样点比较亮度）
        if (x < w - step && y < h - step) {
          const nx: number = (y * w + (x + step)) * 4
          const ny: number = ((y + step) * w + x) * 4
          const rBri: number = 0.299 * px[nx] + 0.587 * px[nx + 1] + 0.114 * px[nx + 2]
          const dBri: number = 0.299 * px[ny] + 0.587 * px[ny + 1] + 0.114 * px[ny + 2]
          const dx: number = Math.abs(rBri - bri)
          const dy: number = Math.abs(dBri - bri)
          if (dx > EDGE_BRIGHTNESS_DELTA || dy > EDGE_BRIGHTNESS_DELTA) {
            edgeCnt++
            if (dy > dx) horiEdgeCnt++  // 垂直方向梯度大 → 水平边缘（楼梯条纹）
            if (y >= h2) botEdgeCnt++   // 下段边缘
          }
        }

        // 肤色检测
        if (r > 95 && g > 40 && b > 20 &&
          Math.max(r, g, b) - Math.min(r, g, b) > 15 &&
          Math.abs(r - g) > 15 && r > g && r > b) {
          skinCnt++
        }
      }
    }

    const valid: number = sampledCnt > 0 ? sampledCnt : 1

    feats.meanBrightness = totalBri / valid
    feats.redMean = totalR / valid
    feats.greenMean = totalG / valid
    feats.blueMean = totalB / valid
    feats.darkRatio = darkCnt / valid
    feats.topThirdBrightness = topCnt > 0 ? topBri / topCnt : 0
    feats.midThirdBrightness = midCnt > 0 ? midBri / midCnt : 0
    feats.botThirdBrightness = botCnt > 0 ? botBri / botCnt : 0
    feats.topThirdRedRatio = topCnt > 0 ? topRedCnt / topCnt : 0
    feats.edgeDensity = edgeCnt / valid
    feats.horizontalEdgeRatio = edgeCnt > 0 ? horiEdgeCnt / edgeCnt : 0
    feats.botThirdEdgeDensity = botPixCnt > 0 ? botEdgeCnt / botPixCnt : 0
    feats.skinRatio = skinCnt / valid

    // 亮度标准差（字段名沿用旧实现 brightnessVariance，保证替换前后同量纲）
    let varSum: number = 0
    for (let y: number = 0; y < h; y += step) {
      for (let x: number = 0; x < w; x += step) {
        const off: number = (y * w + x) * 4
        const bri: number = 0.299 * px[off] + 0.587 * px[off + 1] + 0.114 * px[off + 2]
        const d: number = bri - feats.meanBrightness
        varSum += d * d
      }
    }
    feats.brightnessVariance = Math.sqrt(varSum / valid)

    return feats
  }
}
