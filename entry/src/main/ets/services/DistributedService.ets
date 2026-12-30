import { vibrator } from '@kit.SensorServiceKit'
import { hilog } from '@kit.PerformanceAnalysisKit'

const TAG = 'DistributedService'

/**
 * 震动反馈服务 — 手机震动 + 手表协同(规划中)
 * - vibrate 返回平台是否接受请求；stopVibrate 异步等待并吞掉失败；
 * - 所有震动操作串行执行（tail），世代号 generation 确保：被更新请求或停止覆盖的旧 start
 *   即使迟到返回，也会立即撤销本次启动，不能把震动重新打开；
 * - 旧 stop 只能运行在自己的队列位置，无法停掉排在其后的新震动。
 */
export class DistributedService {
  private generation: number = 0
  private tail: Promise<void> = Promise.resolve()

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
        await vibrator.startVibration({
          type: 'time',
          duration: duration
        }, {
          id: 1,
          usage: intensity > 200 ? 'alarm' : 'notification'
        })
      } catch (e) {
        hilog.error(0x0001, TAG, `Vibrate error: ${JSON.stringify(e)}`)
        return false
      }
      if (gen !== this.generation) {
        // 已被新请求或停止覆盖：撤销本次迟到启动的震动
        await this.safeStop()
        return false
      }
      hilog.info(0x0001, TAG, `Vibrate requested: ${duration}ms`)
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

  watchVibrate(duration: number = 300): void {
    hilog.warn(0x0001, TAG, 'Watch vibration not implemented - using phone vibrate')
    this.vibrate(duration, 255).then((ok: boolean): void => {
      if (!ok) {
        hilog.warn(0x0001, TAG, 'Watch vibration fallback request failed')
      }
    })
  }

  private async safeStop(): Promise<void> {
    try {
      await vibrator.stopVibration()
    } catch (e) {
      hilog.error(0x0001, TAG, `Stop vibrate error: ${JSON.stringify(e)}`)
    }
  }
}
