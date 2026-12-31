import { describe, it, expect } from '@ohos/hypium';
import { VibrationCore, VibrationPort } from '../main/ets/services/VibrationCore';

class FakeVibrationPort implements VibrationPort {
  events: string[] = []
  deferStartCount: number = 0
  rejectStart: boolean = false
  rejectStop: boolean = false
  private startResolvers: Array<() => void> = []

  start(duration: number, intensity: number): Promise<void> {
    this.events.push('start')
    if (this.rejectStart) {
      return Promise.reject(new Error('start rejected'))
    }
    if (this.deferStartCount > 0) {
      this.deferStartCount--
      return new Promise<void>((resolve: (value: void) => void): void => {
        this.startResolvers.push((): void => { resolve() })
      })
    }
    return Promise.resolve()
  }

  stop(): Promise<void> {
    this.events.push('stop')
    if (this.rejectStop) {
      return Promise.reject(new Error('stop rejected'))
    }
    return Promise.resolve()
  }

  resolveNextStart(): void {
    if (this.startResolvers.length > 0) {
      const resolver: () => void = this.startResolvers[0]
      this.startResolvers.splice(0, 1)
      resolver()
    }
  }
}

function flush(): Promise<void> {
  let p: Promise<void> = Promise.resolve()
  for (let i = 0; i < 10; i++) {
    p = p.then((): void => {})
  }
  return p
}

export default function vibrationCoreTest() {
  describe('VibrationCore(FakePort)', () => {
    it('start_stop_start_in_order', 0, async () => {
      const port = new FakeVibrationPort()
      const core = new VibrationCore(port)
      const r1: boolean = await core.vibrate(500, 200)
      expect(r1).assertTrue()
      await core.stopVibrate()
      const r2: boolean = await core.vibrate(500, 255)
      expect(r2).assertTrue()
      expect(port.events.length).assertEqual(3)
      expect(port.events[0]).assertEqual('start')
      expect(port.events[1]).assertEqual('stop')
      expect(port.events[2]).assertEqual('start')
    });

    it('rejected_start_returns_false_and_queue_recovers', 0, async () => {
      const port = new FakeVibrationPort()
      const core = new VibrationCore(port)
      port.rejectStart = true
      const r1: boolean = await core.vibrate(500, 200)
      expect(r1).assertEqual(false)
      port.rejectStart = false
      const r2: boolean = await core.vibrate(500, 200)
      expect(r2).assertTrue()
      expect(port.events.length).assertEqual(2)
    });

    it('rejected_stop_is_swallowed_and_next_start_works', 0, async () => {
      const port = new FakeVibrationPort()
      const core = new VibrationCore(port)
      await core.vibrate(500, 200)
      port.rejectStop = true
      await core.stopVibrate()
      port.rejectStop = false
      const r: boolean = await core.vibrate(500, 200)
      expect(r).assertTrue()
      expect(port.events.length).assertEqual(3)
    });

    it('stale_start_is_revoked_and_old_stop_does_not_stop_new_request', 0, async () => {
      const port = new FakeVibrationPort()
      port.deferStartCount = 1
      const core = new VibrationCore(port)
      const p1: Promise<boolean> = core.vibrate(500, 200) // A：延迟 resolve
      await flush()
      expect(port.events.length).assertEqual(1)
      expect(port.events[0]).assertEqual('start')
      // A 仍在平台调用中：排队 stop，再排队新的 start B
      const pStop: Promise<void> = core.stopVibrate()
      const p3: Promise<boolean> = core.vibrate(500, 200)
      await flush()
      expect(port.events.length).assertEqual(1)
      port.resolveNextStart()
      const r1: boolean = await p1
      expect(r1).assertEqual(false)
      await pStop
      const r3: boolean = await p3
      expect(r3).assertTrue()
      // 轨迹：A start → A 迟到返回被撤销 stop → 排队的 stop → B start
      expect(port.events.length).assertEqual(4)
      expect(port.events[0]).assertEqual('start')
      expect(port.events[1]).assertEqual('stop')
      expect(port.events[2]).assertEqual('stop')
      expect(port.events[3]).assertEqual('start')
    });
  });
}
