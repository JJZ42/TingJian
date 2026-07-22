import { vibrator } from '@kit.SensorServiceKit'
import { hilog } from '@kit.PerformanceAnalysisKit'

const TAG = 'DistributedService'

/**
 * 震动反馈服务 — 手机震动 + 手表协同(规划中)
 */
export class DistributedService {
  vibrate(duration: number = 500, intensity: number = 200): void {
    try {
      vibrator.startVibration({
        type: 'time',
        duration: duration
      }, {
        id: 1,
        usage: intensity > 200 ? 'alarm' : 'notification'
      })
      hilog.info(0x0001, TAG, `Vibrating: ${duration}ms`)
    } catch (e) {
      hilog.error(0x0001, TAG, `Vibrate error: ${JSON.stringify(e)}`)
    }
  }

  stopVibrate(): void {
    try {
      vibrator.stopVibration()
    } catch (e) {
      hilog.error(0x0001, TAG, `Stop vibrate error: ${JSON.stringify(e)}`)
    }
  }

  watchVibrate(duration: number = 300): void {
    hilog.warn(0x0001, TAG, 'Watch vibration not implemented - using phone vibrate')
    this.vibrate(duration, 255)
  }
}
