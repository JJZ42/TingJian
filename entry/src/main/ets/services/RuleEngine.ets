import { image } from '@kit.ImageKit'
import { ImageFeatures } from '../model/DetectionResult'
import { FeatureExtractor } from './FeatureExtractor'

/**
 * 规则引擎的鸿蒙适配层：从 PixelMap 读取 RGBA 像素，再交给 FeatureExtractor 提取特征。
 * 读取失败（尺寸非法 / 读像素异常）会抛出 Error，由引擎边界统一转换成 FAILED 结果；
 * 不再吞掉异常后返回全零特征（全零特征会被分类器误判成平滑场景）。
 */
export class RuleEngine {
  static extractFeatures(pixelMap: image.PixelMap): ImageFeatures {
    const info: image.ImageInfo = pixelMap.getImageInfoSync()
    const w: number = info.size.width
    const h: number = info.size.height
    if (w <= 0 || h <= 0) {
      throw new Error('invalid image size')
    }
    const buf: ArrayBuffer = new ArrayBuffer(w * h * 4)
    pixelMap.readPixelsToBufferSync(buf)
    const px: Uint8Array = new Uint8Array(buf)
    return FeatureExtractor.extract(px, w, h)
  }
}
