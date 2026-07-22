import { ImageFeatures } from '../model/DetectionResult'
import { image } from '@kit.ImageKit'

const TAG = 'RuleEngine'

/**
 * 轻量规则引擎 — 基于图像特征分析的离线场景识别
 */
export class RuleEngine {
  static extractFeatures(pixelMap: image.PixelMap): ImageFeatures {
    const features = new ImageFeatures()
    try {
      const imageInfo: image.ImageInfo = pixelMap.getImageInfoSync()
      const width: number = imageInfo.size.width
      const height: number = imageInfo.size.height

      if (width === 0 || height === 0) {
        return features
      }

      const buffer: ArrayBuffer = new ArrayBuffer(width * height * 4)
      pixelMap.readPixelsToBufferSync(buffer)
      const pixels: Uint8Array = new Uint8Array(buffer)

      let totalBrightness: number = 0
      let totalRed: number = 0
      let totalGreen: number = 0
      let totalBlue: number = 0
      let upperBrightness: number = 0
      let lowerBrightness: number = 0
      let upperCount: number = 0
      let lowerCount: number = 0
      let edgeCount: number = 0
      let skinCount: number = 0
      const pixelCount: number = width * height
      const halfHeight: number = Math.floor(height / 2)
      const step: number = 4

      for (let y: number = 0; y < height; y += step) {
        for (let x: number = 0; x < width; x += step) {
          const offset: number = (y * width + x) * 4
          if (offset + 3 >= pixels.length) {
            continue
          }

          const r: number = pixels[offset]
          const g: number = pixels[offset + 1]
          const b: number = pixels[offset + 2]
          const brightness: number = 0.299 * r + 0.587 * g + 0.114 * b

          totalBrightness += brightness
          totalRed += r
          totalGreen += g
          totalBlue += b

          if (y < halfHeight) {
            upperBrightness += brightness
            upperCount++
          } else {
            lowerBrightness += brightness
            lowerCount++
          }

          if (x < width - step && y < height - step) {
            const nextX: number = (y * width + (x + step)) * 4
            const nextY: number = ((y + step) * width + x) * 4
            if (nextX + 3 < pixels.length && nextY + 3 < pixels.length) {
              const dx: number = Math.abs(
                (0.299 * pixels[nextX] + 0.587 * pixels[nextX + 1] + 0.114 * pixels[nextX + 2]) - brightness
              )
              const dy: number = Math.abs(
                (0.299 * pixels[nextY] + 0.587 * pixels[nextY + 1] + 0.114 * pixels[nextY + 2]) - brightness
              )
              if (dx > 30 || dy > 30) {
                edgeCount++
              }
            }
          }

          if (r > 95 && g > 40 && b > 20 &&
            Math.max(r, g, b) - Math.min(r, g, b) > 15 &&
            Math.abs(r - g) > 15 && r > g && r > b) {
            skinCount++
          }
        }
      }

      const sampledCount: number = Math.ceil(pixelCount / (step * step))
      const validCount: number = sampledCount > 0 ? sampledCount : 1

      features.meanBrightness = totalBrightness / validCount
      features.redMean = totalRed / validCount
      features.greenMean = totalGreen / validCount
      features.blueMean = totalBlue / validCount
      features.upperHalfBrightness = upperCount > 0 ? upperBrightness / upperCount : 0
      features.lowerHalfBrightness = lowerCount > 0 ? lowerBrightness / lowerCount : 0
      features.edgeDensity = edgeCount / validCount
      features.skinRatio = skinCount / validCount

      let varianceSum: number = 0
      for (let y: number = 0; y < height; y += step) {
        for (let x: number = 0; x < width; x += step) {
          const offset: number = (y * width + x) * 4
          if (offset + 2 >= pixels.length) {
            continue
          }
          const brightness: number = 0.299 * pixels[offset] + 0.587 * pixels[offset + 1] + 0.114 * pixels[offset + 2]
          const diff: number = brightness - features.meanBrightness
          varianceSum += diff * diff
        }
      }
      features.brightnessVariance = Math.sqrt(varianceSum / validCount)

    } catch (e) {
      // ignore
    }

    return features
  }
}
