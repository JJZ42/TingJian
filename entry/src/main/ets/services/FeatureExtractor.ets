import { ImageFeatures } from '../model/DetectionResult'

const SAMPLE_STEP: number = 2
const EDGE_BRIGHTNESS_DELTA: number = 18
const DARK_BRIGHTNESS: number = 50
/** 边缘统计的规范网格边长：先按块平均缩到约 256 网格，再做相邻比较 */
const CANONICAL_GRID_SIZE: number = 256

/**
 * 纯像素特征提取（不依赖鸿蒙 API，可被本地单测/离线脚本直接运行）。
 * 输入：RGBA_8888 排列的像素缓冲（每像素 4 字节）与宽高。
 * 亮度/颜色：x、y 均按 SAMPLE_STEP 步进；比例统一以「实际采样点数」为分母。
 * 边缘：按 block×block 块平均构建约 256×256 的规范亮度网格，再在网格上比较相邻亮度。
 *       原来的 step=2 点采样的边缘密度会随解码缩放算法剧烈变化（例如同一张
 *       障碍物图在最近邻放大时 ed=0.155、双线性时 ed=0.294，导致同一规则在
 *       不同设备上时好时坏）；块平均对最近邻/双线性等重采样不敏感，使阈值
 *       在不同解码缩放实现间保持同一口径。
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
    const block: number = Math.max(1, Math.floor(Math.min(w, h) / CANONICAL_GRID_SIZE))
    const gridW: number = Math.floor(w / block)
    const gridH: number = Math.floor(h / block)
    const grid: Float64Array = new Float64Array(gridW * gridH)
    const gridLimitX: number = gridW * block
    const gridLimitY: number = gridH * block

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
    let darkCnt: number = 0
    let skinCnt: number = 0
    let sampledCnt: number = 0

    for (let y: number = 0; y < h; y++) {
      const gy: number = y < gridLimitY ? Math.floor(y / block) : -1
      for (let x: number = 0; x < w; x++) {
        const off: number = (y * w + x) * 4
        const r: number = px[off]
        const g: number = px[off + 1]
        const b: number = px[off + 2]
        const bri: number = 0.299 * r + 0.587 * g + 0.114 * b
        if (gy >= 0 && x < gridLimitX) {
          grid[gy * gridW + Math.floor(x / block)] += bri
        }
        if (y % step !== 0 || x % step !== 0) {
          continue
        }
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
    const blockArea: number = block * block
    for (let i: number = 0; i < grid.length; i++) {
      grid[i] /= blockArea
    }

    // 在规范网格上做边缘统计：只比较右邻/下邻，分母为网格节点数
    const gridH2: number = Math.floor(2 * gridH / 3)
    let edgeCnt: number = 0
    let horiEdgeCnt: number = 0
    let botEdgeCnt: number = 0
    let botNodeCnt: number = 0
    for (let y: number = 0; y < gridH; y++) {
      for (let x: number = 0; x < gridW; x++) {
        if (y >= gridH2) {
          botNodeCnt++
        }
        if (x >= gridW - 1 || y >= gridH - 1) {
          continue
        }
        const v: number = grid[y * gridW + x]
        const dx: number = Math.abs(grid[y * gridW + x + 1] - v)
        const dy: number = Math.abs(grid[(y + 1) * gridW + x] - v)
        if (dx > EDGE_BRIGHTNESS_DELTA || dy > EDGE_BRIGHTNESS_DELTA) {
          edgeCnt++
          if (dy > dx) horiEdgeCnt++  // 垂直方向梯度大 → 水平边缘（楼梯条纹）
          if (y >= gridH2) botEdgeCnt++   // 下段边缘
        }
      }
    }
    const gridNodes: number = gridW * gridH > 0 ? gridW * gridH : 1

    feats.meanBrightness = totalBri / valid
    feats.redMean = totalR / valid
    feats.greenMean = totalG / valid
    feats.blueMean = totalB / valid
    feats.darkRatio = darkCnt / valid
    feats.topThirdBrightness = topCnt > 0 ? topBri / topCnt : 0
    feats.midThirdBrightness = midCnt > 0 ? midBri / midCnt : 0
    feats.botThirdBrightness = botCnt > 0 ? botBri / botCnt : 0
    feats.topThirdRedRatio = topCnt > 0 ? topRedCnt / topCnt : 0
    feats.edgeDensity = edgeCnt / gridNodes
    feats.horizontalEdgeRatio = edgeCnt > 0 ? horiEdgeCnt / edgeCnt : 0
    feats.botThirdEdgeDensity = botNodeCnt > 0 ? botEdgeCnt / botNodeCnt : 0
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
