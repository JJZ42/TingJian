import { ImageFeatures } from '../model/DetectionResult'
import { image } from '@kit.ImageKit'

const TAG = 'RuleEngine'

/**
 * 轻量规则引擎 — 基于三段式图像特征分析的离线场景识别
 * 上1/3→红绿灯  中1/3→路面  下1/3→障碍物/楼梯
 */
export class RuleEngine {
  static extractFeatures(pixelMap: image.PixelMap): ImageFeatures {
    const feats = new ImageFeatures()
    try {
      const info: image.ImageInfo = pixelMap.getImageInfoSync()
      const w: number = info.size.width
      const h: number = info.size.height
      if (w === 0 || h === 0) return feats

      const buf: ArrayBuffer = new ArrayBuffer(w * h * 4)
      pixelMap.readPixelsToBufferSync(buf)
      const px: Uint8Array = new Uint8Array(buf)

      const step: number = 2
      const h1: number = Math.floor(h / 3)         // 上段结束行
      const h2: number = Math.floor(2 * h / 3)     // 中段结束行
      const totalPixels: number = w * h

      // 累加器
      let totalBri: number = 0; let totalR: number = 0; let totalG: number = 0; let totalB: number = 0
      let topBri: number = 0; let midBri: number = 0; let botBri: number = 0
      let topCnt: number = 0; let midCnt: number = 0; let botCnt: number = 0
      let topRedCnt: number = 0
      let edgeCnt: number = 0; let horiEdgeCnt: number = 0
      let botEdgeCnt: number = 0; let botPixCnt: number = 0
      let darkCnt: number = 0
      let skinCnt: number = 0

      for (let y: number = 0; y < h; y += step) {
        for (let x: number = 0; x < w; x += step) {
          const off: number = (y * w + x) * 4
          if (off + 3 >= px.length) continue

          const r: number = px[off]; const g: number = px[off + 1]; const b: number = px[off + 2]
          const bri: number = 0.299 * r + 0.587 * g + 0.114 * b

          totalBri += bri; totalR += r; totalG += g; totalB += b
          if (bri < 50) darkCnt++

          // 三段分区
          if (y < h1) { topBri += bri; topCnt++; if (r > 150 && r > g + 40 && r > b + 40) topRedCnt++ }
          else if (y < h2) { midBri += bri; midCnt++ }
          else { botBri += bri; botCnt++; botPixCnt++ }

          // 边缘检测
          if (x < w - step && y < h - step) {
            const nx: number = (y * w + (x + step)) * 4
            const ny: number = ((y + step) * w + x) * 4
            if (nx + 3 < px.length && ny + 3 < px.length) {
              const rBri: number = 0.299 * px[nx] + 0.587 * px[nx + 1] + 0.114 * px[nx + 2]
              const dBri: number = 0.299 * px[ny] + 0.587 * px[ny + 1] + 0.114 * px[ny + 2]
              const dx: number = Math.abs(rBri - bri)
              const dy: number = Math.abs(dBri - bri)
              if (dx > 18 || dy > 18) {
                edgeCnt++
                if (dy > dx) horiEdgeCnt++  // 垂直方向梯度大→水平边缘(楼梯条纹)
                if (y >= h2) botEdgeCnt++   // 下段边缘
              }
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

      const sampCount: number = Math.ceil(totalPixels / (step * step))
      const valid: number = sampCount > 0 ? sampCount : 1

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

      // 亮度方差
      let varSum: number = 0
      for (let y: number = 0; y < h; y += step) {
        for (let x: number = 0; x < w; x += step) {
          const off: number = (y * w + x) * 4
          if (off + 2 >= px.length) continue
          const bri: number = 0.299 * px[off] + 0.587 * px[off + 1] + 0.114 * px[off + 2]
          const d: number = bri - feats.meanBrightness
          varSum += d * d
        }
      }
      feats.brightnessVariance = Math.sqrt(varSum / valid)

    } catch (e) { /* ignore */ }
    return feats
  }
}
