import { describe, it, expect } from '@ohos/hypium';
import { ResultDedup } from '../main/ets/services/ResultDedup';
import { DetectionResult, ResultStatus } from '../main/ets/model/DetectionResult';
import { SceneType, DangerLevel } from '../main/ets/model/SceneType';

function makeResult(scene: SceneType, danger: DangerLevel, text: string): DetectionResult {
  const r = new DetectionResult(scene, danger, 0.7, text);
  r.status = ResultStatus.OK;
  return r;
}

export default function resultDedupTest() {
  describe('ResultDedup', () => {
    it('notifies_first_event', 0, () => {
      const dedup = new ResultDedup(2000);
      const out = dedup.accept(makeResult(SceneType.SIDEWALK, DangerLevel.SAFE, 'first'), 1000);
      expect(out.ttsText).assertEqual('first');
    });

    it('silences_same_event_within_window_preserving_decision', 0, () => {
      const dedup = new ResultDedup(2000);
      dedup.accept(makeResult(SceneType.STAIRS, DangerLevel.DANGER, 'first'), 1000);
      const second = makeResult(SceneType.STAIRS, DangerLevel.DANGER, 'second');
      const out = dedup.accept(second, 1500);
      expect(out.ttsText).assertEqual('');
      expect(out.shouldVibrate).assertEqual(false);
      expect(out.shouldWatchVibrate).assertEqual(false);
      expect(out.sceneType).assertEqual(SceneType.STAIRS);
      expect(out.dangerLevel).assertEqual(DangerLevel.DANGER);
      expect(out.status).assertEqual(ResultStatus.OK);
      expect(out.confidence).assertEqual(0.7);
      expect(out.timestamp).assertEqual(second.timestamp);
      expect(dedup.getSuppressedCount()).assertEqual(1);
    });

    it('notifies_again_after_cool_down_window', 0, () => {
      const dedup = new ResultDedup(2000);
      dedup.accept(makeResult(SceneType.SIDEWALK, DangerLevel.SAFE, 'a'), 1000);
      const out = dedup.accept(makeResult(SceneType.SIDEWALK, DangerLevel.SAFE, 'b'), 3000);
      expect(out.ttsText).assertEqual('b');
    });

    it('risk_upgrade_interrupts_cooldown', 0, () => {
      const dedup = new ResultDedup(2000);
      dedup.accept(makeResult(SceneType.OBSTACLE, DangerLevel.WARNING, 'warn'), 1000);
      const out = dedup.accept(makeResult(SceneType.OBSTACLE, DangerLevel.DANGER, 'danger'), 1100);
      expect(out.ttsText).assertEqual('danger');
      expect(out.shouldVibrate).assertEqual(true);
    });

    it('scene_change_interrupts_cooldown', 0, () => {
      const dedup = new ResultDedup(2000);
      dedup.accept(makeResult(SceneType.STAIRS, DangerLevel.DANGER, 'a'), 1000);
      const out = dedup.accept(makeResult(SceneType.VEHICLE, DangerLevel.DANGER, 'b'), 1100);
      expect(out.ttsText).assertEqual('b');
    });

    it('repeated_insufficient_frames_are_silenced', 0, () => {
      const dedup = new ResultDedup(2000);
      const first = DetectionResult.insufficient('画面缺少可用特征', '证据不足：画面缺少可用特征');
      const out1 = dedup.accept(first, 1000);
      expect(out1.ttsText.indexOf('证据不足') >= 0).assertTrue();
      const second = DetectionResult.insufficient('画面缺少可用特征', '证据不足：画面缺少可用特征');
      const out2 = dedup.accept(second, 1100);
      expect(out2.ttsText).assertEqual('');
      expect(out2.reason).assertEqual('画面缺少可用特征');
      expect(out2.status).assertEqual(ResultStatus.INSUFFICIENT);
    });

    it('reset_clears_cooldown_history', 0, () => {
      const dedup = new ResultDedup(2000);
      dedup.accept(makeResult(SceneType.STAIRS, DangerLevel.DANGER, 'a'), 1000);
      dedup.reset();
      const out = dedup.accept(makeResult(SceneType.STAIRS, DangerLevel.DANGER, 'b'), 1100);
      expect(out.ttsText).assertEqual('b');
    });
  });
}
