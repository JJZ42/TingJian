/** 震动平台端口（生产由 DistributedService 用 @kit.SensorServiceKit 实现，测试用 Fake） */
export interface VibrationPort {
  start(duration: number, intensity: number): Promise<void>
  stop(): Promise<void>
}

/**
 * 震动通道核心（纯逻辑，可在 Host 侧测试）。
 * - 串行执行 start/stop（tail + gate），世代号 generation 让被覆盖的旧 start 在返回后立即尝试撤销；
 * - 平台正常 settle 时可保证：旧 start 不会保持开启、旧 stop 不会停掉其后的新震动；
 * - 平台拒绝时只记录“撤销/停止失败”无法保证物理已停；平台 Promise 长期挂起会阻塞后续队列。
 *   这两个边界不能仅靠串行队列解决，需真机与平台行为确认。
 */
export class VibrationCore {
  private port: VibrationPort
  private generation: number = 0
  private tail: Promise<void> = Promise.resolve()

  constructor(port: VibrationPort) {
    this.port = port
  }

  async vibrate(duration: number = 500, intensity: number = 200): Promise<boolean> {
    const gen: number = this.generation + 1
    this.generation = gen
    let release: () => void = (): void => {}
    const gate: Promise<void> = new Promise<void>((resolve: (value: void) => void): void => {
      release = (): void => { resolve() }
    })
    const previous: Promise<void> = this.tail
    this.tail = previous.then((): Promise<void> => gate)
    try {
      await previous
      if (gen !== this.generation) {
        return false
      }
      try {
        await this.port.start(duration, intensity)
      } catch (e) {
        return false
      }
      if (gen !== this.generation) {
        await this.safeStop()
        return false
      }
      return true
    } finally {
      release()
    }
  }

  async stopVibrate(): Promise<void> {
    this.generation = this.generation + 1
    let release: () => void = (): void => {}
    const gate: Promise<void> = new Promise<void>((resolve: (value: void) => void): void => {
      release = (): void => { resolve() }
    })
    const previous: Promise<void> = this.tail
    this.tail = previous.then((): Promise<void> => gate)
    try {
      await previous
      await this.safeStop()
    } finally {
      release()
    }
  }

  private async safeStop(): Promise<void> {
    try {
      await this.port.stop()
    } catch (e) {
      // 平台拒绝：无法确认物理已停，等待后续重试或真机行为
    }
  }
}
