import { describe, it, expect } from '@ohos/hypium';
import { SceneClassifier } from '../main/ets/services/SceneClassifier';
import { FeatureExtractor } from '../main/ets/services/FeatureExtractor';
import { ImageFeatures, ResultStatus } from '../main/ets/model/DetectionResult';
import { SceneType, DangerLevel, SceneDefaultDanger, DangerLabels } from '../main/ets/model/SceneType';

function demoFeatures(tB: number, mB: number, bB: number, ed: number, bv: number, dr: number,
  bed: number, meanBrightness: number): ImageFeatures {
  const f = new ImageFeatures();
  f.topThirdBrightness = tB;
  f.midThirdBrightness = mB;
  f.botThirdBrightness = bB;
  f.edgeDensity = ed;
  f.brightnessVariance = bv;
  f.darkRatio = dr;
  f.botThirdEdgeDensity = bed;
  f.meanBrightness = meanBrightness;
  return f;
}

function flatWhiteFeatures(): ImageFeatures {
  const w: number = 16;
  const h: number = 16;
  const px: Uint8Array = new Uint8Array(w * h * 4);
  for (let i = 0; i < px.length; i++) {
    px[i] = 255;
  }
  return FeatureExtractor.extract(px, w, h);
}

export default function sceneClassifierTest() {
  describe('SceneClassifier', () => {
    it('keeps_demo_baseline_labels', 0, () => {
      const c = new SceneClassifier();
      const sidewalk = c.classify(demoFeatures(155, 198, 178, 0.007, 24, 0.00, 0.005, 178));
      expect(sidewalk.status).assertEqual(ResultStatus.OK);
      expect(sidewalk.sceneType).assertEqual(SceneType.SIDEWALK);
      expect(sidewalk.dangerLevel).assertEqual(DangerLevel.SAFE);

      const traffic = c.classify(demoFeatures(187, 113, 102, 0.017, 47, 0.00, 0.017, 120));
      expect(traffic.status).assertEqual(ResultStatus.OK);
      expect(traffic.sceneType).assertEqual(SceneType.TRAFFIC_LIGHT);
      expect(traffic.dangerLevel).assertEqual(DangerLevel.CAUTION);

      const stairs = c.classify(demoFeatures(196, 127, 58, 0.036, 72, 0.26, 0.036, 120));
      expect(stairs.status).assertEqual(ResultStatus.OK);
      expect(stairs.sceneType).assertEqual(SceneType.STAIRS);
      expect(stairs.dangerLevel).assertEqual(DangerLevel.DANGER);

      const obstacle = c.classify(demoFeatures(126, 126, 126, 0.294, 64, 0.28, 0.294, 126));
      expect(obstacle.status).assertEqual(ResultStatus.OK);
      expect(obstacle.sceneType).assertEqual(SceneType.OBSTACLE);
      expect(obstacle.dangerLevel).assertEqual(DangerLevel.WARNING);

      const vehicle = c.classify(demoFeatures(80, 46, 76, 0.040, 36, 0.38, 0.040, 60));
      expect(vehicle.status).assertEqual(ResultStatus.OK);
      expect(vehicle.sceneType).assertEqual(SceneType.VEHICLE);
      expect(vehicle.dangerLevel).assertEqual(DangerLevel.DANGER);
    });

    it('pure_color_input_is_insufficient_and_not_assessed', 0, () => {
      const c = new SceneClassifier();
      const r = c.classify(flatWhiteFeatures());
      expect(r.status).assertEqual(ResultStatus.INSUFFICIENT);
      expect(r.sceneType).assertEqual(SceneType.UNKNOWN);
      expect(r.dangerLevel).assertEqual(DangerLevel.UNKNOWN);
      expect(r.shouldVibrate).assertEqual(false);
      expect(r.confidence).assertEqual(0);
      expect(r.ttsText.indexOf('证据不足') >= 0).assertTrue();
    });

    it('zero_features_do_not_fall_into_sidewalk', 0, () => {
      // 旧实现读取失败返回全零特征后会落入平滑人行道分支
      const c = new SceneClassifier();
      const r = c.classify(new ImageFeatures());
      expect(r.status).assertEqual(ResultStatus.INSUFFICIENT);
      expect(r.dangerLevel).assertEqual(DangerLevel.UNKNOWN);
    });

    it('unmatched_features_return_insufficient_not_safe', 0, () => {
      const c = new SceneClassifier();
      // 不触发低信息门控，也不命中任何场景分支
      const f = demoFeatures(100, 100, 100, 0.10, 45, 0.20, 0.10, 100);
      const r = c.classify(f);
      expect(r.status).assertEqual(ResultStatus.INSUFFICIENT);
      expect(r.sceneType).assertEqual(SceneType.UNKNOWN);
      expect(r.dangerLevel).assertEqual(DangerLevel.UNKNOWN);
      expect(r.ttsText.indexOf('证据不足') >= 0).assertTrue();
    });

    it('near_threshold_brightness_variant_is_refused', 0, () => {
      const c = new SceneClassifier();
      // 红绿灯样图 RGB x0.8 的特征：tB 贴着 150、bv 贴着 40。
      // 旧实现会落进平滑人行道分支（79%）；加裕度门控后应拒判。
      const f = demoFeatures(149.7, 90.4, 81.6, 0.016, 37.9, 0.00, 0.016, 90);
      const r = c.classify(f);
      expect(r.status).assertEqual(ResultStatus.INSUFFICIENT);
      expect(r.dangerLevel).assertEqual(DangerLevel.UNKNOWN);
    });

    it('moderate_brightness_variant_stays_traffic_light', 0, () => {
      const c = new SceneClassifier();
      // 红绿灯样图 RGB x1.2 的特征：旧实现会被误判成楼梯（危险），应稳住为路口
      const f = demoFeatures(223.6, 135.6, 122.4, 0.016, 53.1, 0.00, 0.016, 135);
      const r = c.classify(f);
      expect(r.status).assertEqual(ResultStatus.OK);
      expect(r.sceneType).assertEqual(SceneType.TRAFFIC_LIGHT);
      expect(r.dangerLevel).assertEqual(DangerLevel.CAUTION);
    });

    it('ok_text_does_not_promise_safe_passage', 0, () => {
      const c = new SceneClassifier();
      const r = c.classify(demoFeatures(155, 198, 178, 0.007, 24, 0.00, 0.005, 178));
      expect(r.status).assertEqual(ResultStatus.OK);
      expect(r.ttsText.indexOf('图片中可能包含') >= 0).assertTrue();
      expect(r.ttsText.indexOf('不代表通行建议') >= 0).assertTrue();
      expect(r.ttsText.indexOf('安全通行')).assertEqual(-1);
      expect(r.ttsText.indexOf('谨慎通过')).assertEqual(-1);
      expect(r.ttsText.indexOf('请小心绕行')).assertEqual(-1);
      expect(r.ttsText.indexOf('请立即停止')).assertEqual(-1);
    });

    it('unknown_scene_maps_to_unassessed_danger_level', 0, () => {
      expect(SceneDefaultDanger.get(SceneType.UNKNOWN)).assertEqual(DangerLevel.UNKNOWN);
      expect(DangerLabels.get(DangerLevel.UNKNOWN)).assertEqual('未评估');
    });

    it('nearest_scaled_obstacle_is_supported_after_edge_normalization', 0, () => {
      // 模拟器截图实测：最近邻/盒式放大后障碍物特征为 ed=0.155→规范化后约 0.227，
      // bed≈0.221，bv=66，sp=0；按规范化阈值应识别为障碍物，而非证据不足。
      const c = new SceneClassifier();
      const r = c.classify(demoFeatures(126, 126, 126, 0.227, 66, 0.33, 0.221, 126));
      expect(r.status).assertEqual(ResultStatus.OK);
      expect(r.sceneType).assertEqual(SceneType.OBSTACLE);
      expect(r.dangerLevel).assertEqual(DangerLevel.WARNING);
      expect(r.shouldVibrate).assertEqual(true);
    });

    it('screenshot_like_flat_ui_is_refused_as_insufficient', 0, () => {
      // 模拟器把应用首页截图解码为 768 后的规范化特征：
      // tB≈200 mB≈226 bB≈250 ed≈0.074 bv≈59 dr≈0.08 bed≈0.016 sp≈50。
      // 大面积浅色界面 + 少量 UI 线条，不是有纹理的户外人行道。
      const c = new SceneClassifier();
      const r = c.classify(demoFeatures(200, 226, 250, 0.074, 59, 0.08, 0.016, 222));
      expect(r.status).assertEqual(ResultStatus.INSUFFICIENT);
      expect(r.sceneType).assertEqual(SceneType.UNKNOWN);
      expect(r.dangerLevel).assertEqual(DangerLevel.UNKNOWN);
      expect(r.shouldVibrate).assertEqual(false);
      expect(r.confidence).assertEqual(0);
    });

    it('screenshot_like_dense_ui_is_refused_as_insufficient', 0, () => {
      // 更密集的界面截图（结果页/演示页，来自附件 gallery.jpeg 的 768 特征）：
      // tB≈200 mB≈224 bB≈244 ed≈0.149 bv≈63 dr≈0.08 sp≈44 mean≈222。
      // 边缘比首页截图多，单靠 ed 门槛会落进人行道兜底；高亮+低暗部门控应直接拒判。
      const c = new SceneClassifier();
      const r = c.classify(demoFeatures(200, 224, 244, 0.149, 63, 0.08, 0.197, 222));
      expect(r.status).assertEqual(ResultStatus.INSUFFICIENT);
      expect(r.sceneType).assertEqual(SceneType.UNKNOWN);
      expect(r.dangerLevel).assertEqual(DangerLevel.UNKNOWN);
      expect(r.shouldVibrate).assertEqual(false);
      expect(r.confidence).assertEqual(0);
    });

    it('textured_outdoor_sidewalk_still_matches_sidewalk', 0, () => {
      // 真实人行道+树基线：不能因收紧截图负例而把正常户外纹理一并拒掉。
      const c = new SceneClassifier();
      const r = c.classify(demoFeatures(121, 102, 149, 0.277, 57, 0.10, 0.10, 124));
      expect(r.status).assertEqual(ResultStatus.OK);
      expect(r.sceneType).assertEqual(SceneType.SIDEWALK);
      expect(r.dangerLevel).assertEqual(DangerLevel.SAFE);
    });

    it('real_flat_stairs_photo_stays_stairs', 0, () => {
      // 模拟器相册真实楼梯照：tB=128 mB=128 bB=133 ed=0.037 bv=43 bed=0.052
      // dr=0.02 sp=5。旧阈值 bv>40 叠加 10% 裕度要求 bv≥44，会把这张低纹理
      // 楼梯照片拒掉；阈值调整为 38 后，真实照片与演示楼梯样图都能稳定识别。
      const c = new SceneClassifier();
      const r = c.classify(demoFeatures(128, 128, 133, 0.037, 43, 0.02, 0.052, 129));
      expect(r.status).assertEqual(ResultStatus.OK);
      expect(r.sceneType).assertEqual(SceneType.STAIRS);
      expect(r.dangerLevel).assertEqual(DangerLevel.DANGER);
    });
  });
}
