import { describe, it, expect } from '@ohos/hypium';
import { FeedbackState, FeedbackTracker, FeedbackLabels } from '../main/ets/model/FeedbackState';

export default function feedbackStateTest() {
  describe('FeedbackTracker', () => {
    it('idle_then_begin', 0, () => {
      const t = new FeedbackTracker();
      expect(t.getState()).assertEqual(FeedbackState.IDLE);
      expect(t.isBusy()).assertEqual(false);
      expect(t.begin('r1')).assertTrue();
      expect(t.getState()).assertEqual(FeedbackState.REQUESTED);
      expect(t.isBusy()).assertTrue();
      expect(t.begin('r2')).assertEqual(false);
      expect(t.getRequestId()).assertEqual('r1');
    });

    it('start_moves_to_playing_only_for_current_request', 0, () => {
      const t = new FeedbackTracker();
      t.begin('r1');
      expect(t.onStart('other')).assertEqual(false);
      expect(t.getState()).assertEqual(FeedbackState.REQUESTED);
      expect(t.onStart('r1')).assertTrue();
      expect(t.getState()).assertEqual(FeedbackState.PLAYING);
      expect(t.onStart('r1')).assertEqual(false);
    });

    it('complete_moves_to_completed', 0, () => {
      const t = new FeedbackTracker();
      t.begin('r1');
      t.onStart('r1');
      expect(t.onComplete('other')).assertEqual(false);
      expect(t.onComplete('r1')).assertTrue();
      expect(t.getState()).assertEqual(FeedbackState.COMPLETED);
      expect(t.isBusy()).assertEqual(false);
      expect(t.begin('r2')).assertTrue();
    });

    it('stop_and_error_states', 0, () => {
      const t = new FeedbackTracker();
      t.begin('r1');
      t.onStart('r1');
      expect(t.onStop('r1')).assertTrue();
      expect(t.getState()).assertEqual(FeedbackState.STOPPED);

      t.begin('r2');
      t.onStart('r2');
      expect(t.onError('r2')).assertTrue();
      expect(t.getState()).assertEqual(FeedbackState.FAILED);
      expect(t.isBusy()).assertEqual(false);
    });

    it('cancel_is_immediate_and_ignores_late_callbacks', 0, () => {
      const t = new FeedbackTracker();
      t.begin('r1');
      t.onStart('r1');
      t.cancel();
      expect(t.getState()).assertEqual(FeedbackState.STOPPED);
      expect(t.isBusy()).assertEqual(false);
      expect(t.onComplete('r1')).assertEqual(false);
      expect(t.getState()).assertEqual(FeedbackState.STOPPED);

      expect(t.begin('r2')).assertTrue();
      expect(t.onStart('r2')).assertTrue();
      expect(t.getState()).assertEqual(FeedbackState.PLAYING);
      // 旧请求迟到的 onStop 不能影响新请求
      expect(t.onStop('r1')).assertEqual(false);
      expect(t.getState()).assertEqual(FeedbackState.PLAYING);
    });

    it('reset_clears_request', 0, () => {
      const t = new FeedbackTracker();
      t.begin('r1');
      t.reset();
      expect(t.getState()).assertEqual(FeedbackState.IDLE);
      expect(t.getRequestId()).assertEqual('');
      expect(t.isBusy()).assertEqual(false);
      expect(t.onStart('r1')).assertEqual(false);
    });

    it('labels_cover_all_states', 0, () => {
      expect(FeedbackLabels.get(FeedbackState.IDLE)).assertEqual('未启用');
      expect(FeedbackLabels.get(FeedbackState.REQUESTED)).assertEqual('已请求');
      expect(FeedbackLabels.get(FeedbackState.PLAYING)).assertEqual('播放中');
      expect(FeedbackLabels.get(FeedbackState.COMPLETED)).assertEqual('已完成');
      expect(FeedbackLabels.get(FeedbackState.STOPPED)).assertEqual('已停止');
      expect(FeedbackLabels.get(FeedbackState.FAILED)).assertEqual('失败');
    });
  });
}
