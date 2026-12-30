import { vibrator } from '@kit.SensorServiceKit'
import { hilog } from '@kit.PerformanceAnalysisKit'
import { VibrationCore, VibrationPort } from './VibrationCore'

const TAG = 'DistributedService'

/** @kit.SensorServiceKit 震动端口适配 */
class VibratorPort implements VibrationPort {
  async start(duration: number, intensity: number): Promise<void> {
    await vibrator.startVibration({
      type: 'time',
      duration: duration
    }, {
      id: 1,
      usage: intensity > 200 ? 'alarm' : 'notification'
    })
  }

  async stop(): Promise<void> {
    await vibrator.stopVibration()
  }
}

/**
 * 震动反馈服务 — 手机震动 + 手表协同(规划中)。
 * 状态与串行/撤销逻辑在纯逻辑 VibrationCore 中（Host 侧用假 port 测试）；
 * 本类只负责平台适配与日志。旧请求被覆盖时只会“尝试撤销”旧启动；
 * 平台拒绝或挂起时无法保证物理停止（README 已如实声明）。
 */
export class DistributedService {
  private core: VibrationCore = new VibrationCore(new VibratorPort())

  async vibrate(duration: number = 500, intensity: number = 200): Promise<boolean> {
    const requested: boolean = await this.core.vibrate(duration, intensity)
    if (requested) {
      hilog.info(0x0001, TAG, `Vibrate requested: ${duration}ms`)
    } else {
      hilog.warn(0x0001, TAG, `Vibrate skipped or platform rejected: ${duration}ms`)
    }
    return requested
  }

  async stopVibrate(): Promise<void> {
    await this.core.stopVibrate()
  }

  watchVibrate(duration: number = 300): void {
    hilog.warn(0x0001, TAG, 'Watch vibration not implemented - using phone vibrate')
    this.vibrate(duration, 255).then((ok: boolean): void => {
      if (!ok) {
        hilog.warn(0x0001, TAG, 'Watch vibration fallback request failed')
      }
    })
  }
}
