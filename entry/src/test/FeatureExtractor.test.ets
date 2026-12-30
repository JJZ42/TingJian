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
