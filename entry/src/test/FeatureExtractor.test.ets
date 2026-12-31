import { describe, it, expect } from '@ohos/hypium';
import { FeatureExtractor } from '../main/ets/services/FeatureExtractor';

export default function featureExtractorTest() {
  describe('FeatureExtractor', () => {
    it('odd_size_black_uses_actual_sample_count', 0, () => {
      // 3x3 黑图：旧实现分母 ceil(9/4)=3，darkRatio=4/3 越界；修复后应为 1
      const px: Uint8Array = new Uint8Array(3 * 3 * 4);
      const f = FeatureExtractor.extract(px, 3, 3);
      expect(f.darkRatio).assertEqual(1);
      expect(f.meanBrightness).assertEqual(0);
      expect(f.edgeDensity).assertEqual(0);
      expect(f.brightnessVariance).assertEqual(0);
    });

    it('uniform_gray_has_zero_variance_and_no_edges', 0, () => {
      const w: number = 8;
      const h: number = 8;
      const px: Uint8Array = new Uint8Array(w * h * 4);
      for (let i = 0; i < w * h; i++) {
        px[i * 4] = 128;
        px[i * 4 + 1] = 128;
        px[i * 4 + 2] = 128;
        px[i * 4 + 3] = 255;
      }
      const f = FeatureExtractor.extract(px, w, h);
      expect(f.brightnessVariance).assertEqual(0);
      expect(f.edgeDensity).assertEqual(0);
      expect(f.darkRatio).assertEqual(0);
      expect(f.meanBrightness > 127 && f.meanBrightness < 129).assertTrue();
    });

    it('block_averaged_edges_are_stable_for_scaled_texture', 0, () => {
      // 512×512 的 16px 三色方格（等价于 256 原图最近邻放大 2 倍）。
      // 规范网格按 2×2 块平均回 256 后，边缘密度应与 768 口径同量级（约 0.227），
      // 不再出现最近邻放大导致 ed 跌到 0.155 的缩放敏感问题。
      const w: number = 512;
      const h: number = 512;
      const px: Uint8Array = new Uint8Array(w * h * 4);
      for (let y: number = 0; y < h; y++) {
        for (let x: number = 0; x < w; x++) {
          const band: number = (Math.floor(x / 16) + Math.floor(y / 16)) % 3;
          let r: number = 40;
          let g: number = 40;
          let b: number = 40;
          if (band === 1) {
            r = 200;
            g = 200;
            b = 200;
          } else if (band === 2) {
            r = 80;
            g = 180;
            b = 80;
          }
          const off: number = (y * w + x) * 4;
          px[off] = r;
          px[off + 1] = g;
          px[off + 2] = b;
          px[off + 3] = 255;
        }
      }
      const f = FeatureExtractor.extract(px, w, h);
      expect(f.edgeDensity > 0.2 && f.edgeDensity < 0.26).assertTrue();
      expect(f.botThirdEdgeDensity > 0.19 && f.botThirdEdgeDensity < 0.26).assertTrue();
    });

    it('all_ratios_stay_in_unit_interval', 0, () => {
      const w: number = 5;
      const h: number = 7;
      const px: Uint8Array = new Uint8Array(w * h * 4);
      for (let i = 0; i < px.length; i++) {
        px[i] = (i * 37) % 256;
      }
      const f = FeatureExtractor.extract(px, w, h);
      expect(f.darkRatio >= 0 && f.darkRatio <= 1).assertTrue();
      expect(f.edgeDensity >= 0 && f.edgeDensity <= 1).assertTrue();
      expect(f.skinRatio >= 0 && f.skinRatio <= 1).assertTrue();
      expect(f.horizontalEdgeRatio >= 0 && f.horizontalEdgeRatio <= 1).assertTrue();
      expect(f.botThirdEdgeDensity >= 0 && f.botThirdEdgeDensity <= 1).assertTrue();
    });

    it('throws_on_invalid_size_or_short_buffer', 0, () => {
      let threwOnShort: boolean = false;
      try {
        FeatureExtractor.extract(new Uint8Array(3), 2, 2);
      } catch (e) {
        threwOnShort = true;
      }
      expect(threwOnShort).assertTrue();

      let threwOnZero: boolean = false;
      try {
        FeatureExtractor.extract(new Uint8Array(0), 0, 4);
      } catch (e) {
        threwOnZero = true;
      }
      expect(threwOnZero).assertTrue();
    });
  });
}
