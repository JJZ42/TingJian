import { describe, it, expect } from '@ohos/hypium';
import {
  TtsEngineFactory,
  TtsEngineListener,
  TtsEnginePort,
  TtsScheduler,
  TtsServiceCore
} from '../main/ets/services/TtsServiceCore';
import { FeedbackState } from '../main/ets/model/FeedbackState';

class FakeTimer {
  id: number = 0
  due: number = 0
  callback: () => void = () => {}

  constructor(id: number, due: number, callback: () => void) {
    this.id = id
    this.due = due
    this.callback = callback
  }
}

/** 可控时钟：只在 advance() 时触发到期 timer */
class FakeScheduler implements TtsScheduler {
  now: number = 0
  private nextId: number = 1
  private timers: FakeTimer[] = []

  setTimeout(callback: () => void, ms: number): number {
    const id: number = this.nextId
    this.nextId++
    this.timers.push(new FakeTimer(id, this.now + ms, callback))
    return id
  }

  clearTimeout(id: number): void {
    for (let i = 0; i < this.timers.length; i++) {
      if (this.timers[i].id === id) {
        this.timers.splice(i, 1)
        return
      }
    }
  }

  advance(ms: number): void {
    this.now += ms
    let ran: boolean = true
    while (ran) {
      ran = false
      for (let i = 0; i < this.timers.length; i++) {
        if (this.timers[i].due <= this.now) {
          const timer: FakeTimer = this.timers[i]
          this.timers.splice(i, 1)
          timer.callback()
          ran = true
          break
        }
      }
    }
  }

  pendingCount(): number {
    return this.timers.length
  }
}

/** 假语音引擎：记录调用并可手动触发任意回调（含迟到、乱序、错误） */
class FakeEngine implements TtsEnginePort {
  listener: TtsEngineListener | null = null
  speakCalls: string[] = []
  stopCalls: number = 0
  shutdownCalls: number = 0
  setListenerCalls: number = 0
  throwOnStop: boolean = false
  throwOnSpeak: boolean = false
  throwOnSetListener: boolean = false

  setListener(listener: TtsEngineListener): void {
    this.setListenerCalls++
    if (this.throwOnSetListener) {
      throw new Error('setListener failed')
    }
    this.listener = listener
  }

  speak(text: string, requestId: string, queueMode: number): void {
    this.speakCalls.push(requestId)
    if (this.throwOnSpeak) {
      throw new Error('speak failed')
    }
  }

  stop(): void {
    this.stopCalls++
    if (this.throwOnStop) {
      throw new Error('stop failed')
    }
  }

  shutdown(): void {
    this.shutdownCalls++
  }

  emitStart(requestId: string): void {
    if (this.listener !== null) {
      this.listener.onStart(requestId)
    }
  }

  emitComplete(requestId: string, type: number): void {
    if (this.listener !== null) {
      this.listener.onComplete(requestId, type)
    }
  }

  emitStop(requestId: string): void {
    if (this.listener !== null) {
      this.listener.onStop(requestId)
    }
  }

  emitError(requestId: string): void {
    if (this.listener !== null) {
      this.listener.onError(requestId, -1, 'fake error')
    }
  }
}

class FakeFactory implements TtsEngineFactory {
  engine: FakeEngine = new FakeEngine()
  createCalls: number = 0
  defer: boolean = false
  lastAborted: (() => boolean) | null = null
  private resolvers: Array<(engine: TtsEnginePort) => void> = []

  create(isAborted: () => boolean): Promise<TtsEnginePort> {
    this.createCalls++
    this.lastAborted = isAborted
    if (!this.defer) {
      return Promise.resolve(this.engine)
    }
    return new Promise<TtsEnginePort>((resolve: (value: TtsEnginePort) => void): void => {
      this.resolvers.push(resolve)
    })
  }

  resolveAll(): void {
    const pending: Array<(engine: TtsEnginePort) => void> = this.resolvers
    this.resolvers = []
    for (let i = 0; i < pending.length; i++) {
      pending[i](this.engine)
    }
  }
}

/** 让 ensureEngine().then / startSpeech 的微任务链跑完 */
function flush(): Promise<void> {
  let p: Promise<void> = Promise.resolve()
  for (let i = 0; i < 10; i++) {
    p = p.then((): void => {})
  }
  return p
}

export default function ttsServiceTest() {
  describe('TtsServiceCore(FakeEngine)', () => {
    it('type0_is_not_complete_type1_completes', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const id: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(id)
      factory.engine.emitComplete(id, 0)
      expect(core.getState()).assertEqual(FeedbackState.PLAYING)
      factory.engine.emitComplete(id, 1)
      expect(core.getState()).assertEqual(FeedbackState.COMPLETED)
    });

    it('missing_terminal_after_on_start_becomes_unconfirmed', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const id: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(id)
      expect(core.getState()).assertEqual(FeedbackState.PLAYING)
      // onStart 不能清掉看门狗：没有任何终态回调时超时进入 UNCONFIRMED
      scheduler.advance(100)
      expect(core.getState()).assertEqual(FeedbackState.UNCONFIRMED)
    });

    it('stop_without_on_stop_timeout_becomes_stop_unconfirmed', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const id: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(id)
      core.stop()
      expect(core.getState()).assertEqual(FeedbackState.STOPPING)
      expect(factory.engine.stopCalls).assertEqual(1)
      scheduler.advance(99)
      expect(core.getState()).assertEqual(FeedbackState.STOPPING)
      scheduler.advance(1)
      expect(core.getState()).assertEqual(FeedbackState.STOP_UNCONFIRMED)
    });

    it('unconfirmed_stop_retry_reaches_engine_and_on_stop_finishes', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const id: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(id)
      // 丢失终态 → UNCONFIRMED
      scheduler.advance(100)
      expect(core.getState()).assertEqual(FeedbackState.UNCONFIRMED)
      // UNCONFIRMED 时仍必须能停止可能仍在播放的语音
      core.stop()
      expect(factory.engine.stopCalls).assertEqual(1)
      expect(core.getState()).assertEqual(FeedbackState.STOPPING)
      factory.engine.emitStop(id)
      expect(core.getState()).assertEqual(FeedbackState.STOPPED)
    });

    it('stop_exception_then_retry_and_shutdown_still_releases', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const id: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(id)
      factory.engine.throwOnStop = true
      core.stop()
      expect(core.getState()).assertEqual(FeedbackState.STOP_UNCONFIRMED)
      expect(factory.engine.stopCalls).assertEqual(1)
      factory.engine.throwOnStop = false
      core.stop()
      expect(core.getState()).assertEqual(FeedbackState.STOPPING)
      expect(factory.engine.stopCalls).assertEqual(2)
      factory.engine.emitStop(id)
      expect(core.getState()).assertEqual(FeedbackState.STOPPED)
      // stop 抛错时 shutdown 仍会继续调用 engine.shutdown
      factory.engine.throwOnStop = true
      core.shutdown()
      expect(factory.engine.shutdownCalls).assertEqual(1)
    });

    it('a_playing_b_cancelled_before_dispatch_still_stops_engine', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const idA: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(idA)
      expect(core.getState()).assertEqual(FeedbackState.PLAYING)
      // 同一轮发起 B 后立刻取消：B 尚未派发，但物理通道上 A 可能仍在播放
      core.speak('B')
      core.stop()
      expect(factory.engine.speakCalls.length).assertEqual(1)
      expect(factory.engine.stopCalls).assertEqual(1)
      expect(core.getState()).assertEqual(FeedbackState.STOPPING)
      await flush()
      expect(factory.engine.speakCalls.length).assertEqual(1)
      // 引擎 onStop 回执携带物理旧请求 A 的 id，也应把逻辑状态收敛为已停止
      factory.engine.emitStop(idA)
      expect(core.getState()).assertEqual(FeedbackState.STOPPED)
    });

    it('shared_pending_create_disposed_shuts_down_exactly_once', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      factory.defer = true
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      core.speak('B')
      expect(factory.createCalls).assertEqual(1)
      core.shutdown()
      expect(core.getState()).assertEqual(FeedbackState.IDLE)
      if (factory.lastAborted !== null) {
        expect(factory.lastAborted()).assertTrue()
      }
      factory.resolveAll()
      await flush()
      expect(factory.engine.shutdownCalls).assertEqual(1)
    });

    it('set_listener_failure_releases_engine_and_reports_failed', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      factory.engine.throwOnSetListener = true
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      expect(factory.engine.shutdownCalls).assertEqual(1)
      expect(core.getState()).assertEqual(FeedbackState.FAILED)
      scheduler.advance(200)
      expect(core.getState()).assertEqual(FeedbackState.FAILED)
    });

    it('stopping_type1_completes_and_async_error_becomes_stop_unconfirmed', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const id: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(id)
      core.stop()
      expect(core.getState()).assertEqual(FeedbackState.STOPPING)
      factory.engine.emitComplete(id, 1)
      expect(core.getState()).assertEqual(FeedbackState.COMPLETED)

      const scheduler2 = new FakeScheduler()
      const factory2 = new FakeFactory()
      const core2 = new TtsServiceCore(factory2, scheduler2, 100)
      core2.speak('A')
      await flush()
      const id2: string = factory2.engine.speakCalls[0]
      factory2.engine.emitStart(id2)
      core2.stop()
      expect(factory2.engine.stopCalls).assertEqual(1)
      factory2.engine.emitError(id2)
      // 停止中的异步错误不证明硬件已停：STOP_UNCONFIRMED 且允许重试
      expect(core2.getState()).assertEqual(FeedbackState.STOP_UNCONFIRMED)
      core2.stop()
      expect(factory2.engine.stopCalls).assertEqual(2)
      expect(core2.getState()).assertEqual(FeedbackState.STOPPING)
      factory2.engine.emitStop(id2)
      expect(core2.getState()).assertEqual(FeedbackState.STOPPED)
    });

    it('a_playing_b_async_error_keeps_physical_and_retry_reaches_engine', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const idA: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(idA)
      // 抢占发 B：speak 正常提交后平台异步报错；mock 中旧 A 仍可能活跃
      core.speak('B')
      await flush()
      const idB: string = factory.engine.speakCalls[1]
      expect(idB === idA).assertEqual(false)
      factory.engine.emitError(idB)
      expect(core.getState()).assertEqual(FeedbackState.FAILED)
      // 不能因报错就认为物理已停：重置 / stop 必须再次触达引擎
      core.stop()
      expect(factory.engine.stopCalls).assertEqual(1)
      // 旧 A 的迟到 onStop 不能清除已派发请求 B 的物理登记
      factory.engine.emitStop(idA)
      expect(core.getState()).assertEqual(FeedbackState.FAILED)
      core.stop()
      expect(factory.engine.stopCalls).assertEqual(2)
      // 当前物理请求 B 的停止回执才清物理并把逻辑收敛到 STOPPED
      factory.engine.emitStop(idB)
      expect(core.getState()).assertEqual(FeedbackState.STOPPED)
    });

    it('old_a_complete_after_b_error_keeps_physical_and_stop_reaches_engine', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const idA: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(idA)
      core.speak('B')
      await flush()
      const idB: string = factory.engine.speakCalls[1]
      factory.engine.emitError(idB)
      expect(core.getState()).assertEqual(FeedbackState.FAILED)
      // 旧 A 的迟到 type=1 完成回调不能清除 B 的物理登记
      factory.engine.emitComplete(idA, 1)
      expect(core.getState()).assertEqual(FeedbackState.FAILED)
      core.stop()
      expect(factory.engine.stopCalls).assertEqual(1)
    });

    it('stop_timeout_then_error_then_real_stop_recovers_stopped', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const id: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(id)
      core.stop()
      expect(core.getState()).assertEqual(FeedbackState.STOPPING)
      // 停止超时 → STOP_UNCONFIRMED
      scheduler.advance(100)
      expect(core.getState()).assertEqual(FeedbackState.STOP_UNCONFIRMED)
      // 随后先收到错误回调 → FAILED
      factory.engine.emitError(id)
      expect(core.getState()).assertEqual(FeedbackState.FAILED)
      // 真正的停止回执到达，必须把结果收敛回 STOPPED
      factory.engine.emitStop(id)
      expect(core.getState()).assertEqual(FeedbackState.STOPPED)
    });

    it('b_sync_speak_throw_keeps_old_physical_and_stop_reaches_engine', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const idA: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(idA)
      factory.engine.throwOnSpeak = true
      core.speak('B')
      await flush()
      expect(factory.engine.speakCalls.length).assertEqual(2)
      expect(core.getState()).assertEqual(FeedbackState.FAILED)
      core.stop()
      expect(factory.engine.stopCalls).assertEqual(1)
      factory.engine.emitStop(idA)
      expect(core.getState()).assertEqual(FeedbackState.FAILED)
    });

    it('cancelled_b_not_completed_when_old_a_finishes', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const idA: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(idA)
      // B 尚未派发就被取消
      core.speak('B')
      core.stop()
      expect(factory.engine.speakCalls.length).assertEqual(1)
      expect(core.getState()).assertEqual(FeedbackState.STOPPING)
      // 旧 A 自然播完（type=1）：不能让被取消的 B 显示为“已完成”
      factory.engine.emitComplete(idA, 1)
      expect(core.getState()).assertEqual(FeedbackState.STOPPED)
      await flush()
      expect(factory.engine.speakCalls.length).assertEqual(1)
    });

    it('stale_timer_and_old_request_callbacks_do_not_affect_new_request', 0, async () => {
      const scheduler = new FakeScheduler()
      const factory = new FakeFactory()
      const core = new TtsServiceCore(factory, scheduler, 100)
      core.speak('A')
      await flush()
      const idA: string = factory.engine.speakCalls[0]
      factory.engine.emitStart(idA)
      scheduler.advance(60)
      // 抢占：B 开始，A 的旧计时器失效
      core.speak('B')
      await flush()
      const idB: string = factory.engine.speakCalls[1]
      factory.engine.emitStart(idB)
      expect(core.getState()).assertEqual(FeedbackState.PLAYING)
      scheduler.advance(60) // now=120；B 的终态截止是 160
      expect(core.getState()).assertEqual(FeedbackState.PLAYING)
      // 旧请求 A 的迟到回调不影响 B
      factory.engine.emitComplete(idA, 1)
      factory.engine.emitStop(idA)
      expect(core.getState()).assertEqual(FeedbackState.PLAYING)
      scheduler.advance(40) // now=160
      expect(core.getState()).assertEqual(FeedbackState.UNCONFIRMED)
      factory.engine.emitComplete(idB, 1)
      expect(core.getState()).assertEqual(FeedbackState.COMPLETED)
    });
  });
}
