import { describe, it, expect } from '@ohos/hypium';
import { TaskGuard } from '../main/ets/services/TaskGuard';
import { DemoReport } from '../main/ets/services/DemoReport';
import { DetectionResult } from '../main/ets/model/DetectionResult';
import { SceneType, DangerLevel } from '../main/ets/model/SceneType';

function okResult(scene: SceneType): DetectionResult {
  return new DetectionResult(scene, DangerLevel.SAFE, 0.8, '提示');
}

export default function taskAndDemoTest() {
  describe('TaskGuard', () => {
    it('allows_only_one_running_task', 0, () => {
      const guard = new TaskGuard();
      const token = guard.tryBegin();
      expect(token >= 1).assertTrue();
      expect(guard.isBusy()).assertTrue();
      expect(guard.isActive(token)).assertTrue();
      expect(guard.tryBegin()).assertEqual(-1);
      expect(guard.isActive(token)).assertTrue();
    });

    it('finish_clears_busy_but_keeps_latest_token', 0, () => {
      const guard = new TaskGuard();
      const token = guard.tryBegin();
      guard.finish(token);
      expect(guard.isBusy()).assertEqual(false);
      expect(guard.isActive(token)).assertEqual(false);
      expect(guard.isCurrent(token)).assertTrue();
    });

    it('cancel_invalidates_old_token_immediately', 0, () => {
      const guard = new TaskGuard();
      const first = guard.tryBegin();
      guard.cancel();
      expect(guard.isActive(first)).assertEqual(false);
      expect(guard.isCurrent(first)).assertEqual(false);
      expect(guard.isBusy()).assertEqual(false);
      const second = guard.tryBegin();
      expect(second > first).assertTrue();
      expect(guard.isActive(second)).assertTrue();
      expect(guard.isActive(first)).assertEqual(false);
    });

    it('stale_finish_does_not_end_new_task', 0, () => {
      const guard = new TaskGuard();
      const first = guard.tryBegin();
      guard.cancel();
      const second = guard.tryBegin();
      guard.finish(first);
      expect(guard.isBusy()).assertTrue();
      expect(guard.isActive(second)).assertTrue();
    });

    it('new_task_after_normal_finish_gets_new_token', 0, () => {
      const guard = new TaskGuard();
      const first = guard.tryBegin();
      guard.finish(first);
      const second = guard.tryBegin();
      expect(second > first).assertTrue();
      expect(guard.isActive(first)).assertEqual(false);
      expect(guard.isActive(second)).assertTrue();
    });
  });

  describe('DemoReport', () => {
    it('counts_matches_and_actual_scenes', 0, () => {
      const report = new DemoReport();
      const e0 = report.record(0, SceneType.SIDEWALK, okResult(SceneType.SIDEWALK));
      expect(e0.matched).assertTrue();
      expect(e0.actualLabel).assertEqual('人行道');

      const e1 = report.record(1, SceneType.TRAFFIC_LIGHT, okResult(SceneType.SIDEWALK));
      expect(e1.matched).assertEqual(false);
      expect(e1.actualLabel).assertEqual('人行道');

      report.record(2, SceneType.STAIRS, okResult(SceneType.STAIRS));
      expect(report.total()).assertEqual(3);
      expect(report.matchedCount()).assertEqual(2);
      expect(report.distinctSceneCount()).assertEqual(2);
    });

    it('insufficient_and_failed_are_not_matches', 0, () => {
      const report = new DemoReport();
      const e0 = report.record(0, SceneType.TRAFFIC_LIGHT,
        DetectionResult.insufficient('画面缺少可用特征', '证据不足'));
      expect(e0.matched).assertEqual(false);
      expect(e0.actualLabel).assertEqual('证据不足');

      const e1 = report.record(1, SceneType.VEHICLE, DetectionResult.failed('图片数据读取失败'));
      expect(e1.matched).assertEqual(false);
      expect(e1.actualLabel).assertEqual('识别失败');

      expect(report.total()).assertEqual(2);
      expect(report.matchedCount()).assertEqual(0);
      expect(report.distinctSceneCount()).assertEqual(0);
      expect(report.summary()).assertEqual('共处理 2 张，命中 0/2 张，实测 0 类场景');
    });

    it('report_text_shows_expected_and_actual', 0, () => {
      const report = new DemoReport();
      report.record(0, SceneType.SIDEWALK, okResult(SceneType.SIDEWALK));
      report.record(1, SceneType.TRAFFIC_LIGHT, okResult(SceneType.SIDEWALK));
      const text = report.reportText();
      expect(text.indexOf('期望「红绿灯路口」') >= 0).assertTrue();
      expect(text.indexOf('实测「人行道」') >= 0).assertTrue();
      expect(text.indexOf('命中') >= 0).assertTrue();
      expect(text.indexOf('未命中') >= 0).assertTrue();
    });

    it('reset_clears_all_entries', 0, () => {
      const report = new DemoReport();
      report.record(0, SceneType.SIDEWALK, okResult(SceneType.SIDEWALK));
      report.reset();
      expect(report.total()).assertEqual(0);
      expect(report.matchedCount()).assertEqual(0);
      expect(report.reportText()).assertEqual('');
    });
  });
}
