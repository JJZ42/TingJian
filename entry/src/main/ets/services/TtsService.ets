import { media } from '@kit.MediaKit'
import { hilog } from '@kit.PerformanceAnalysisKit'

const TAG = 'TtsService'

/**
 * 语音播报服务 — Demo版使用音效反馈+屏幕文案
 * 复赛规划：接入系统TTS或预录音频文件
 */
export class TtsService {
  private player: media.AVPlayer | null = null
  private speaking: boolean = false

  async speak(text: string): Promise<void> {
    if (text === '' || this.speaking) {
      return
    }
    try {
      this.speaking = true
      hilog.info(0x0001, TAG, `TTS: ${text}`)
      await this.playNotificationSound()
    } catch (e) {
      hilog.error(0x0001, TAG, `Audio error: ${JSON.stringify(e)}`)
    } finally {
      this.speaking = false
    }
  }

  private async playNotificationSound(): Promise<void> {
    try {
      if (this.player !== null) {
        await this.player.release()
        this.player = null
      }
      this.player = await media.createAVPlayer()
      this.player.url = 'system://notification_default'
      await this.player.prepare()
      await this.player.play()
      this.player.on('endOfStream', () => {
        this.releasePlayer()
      })
    } catch (e) {
      hilog.error(0x0001, TAG, `Play sound error: ${JSON.stringify(e)}`)
      this.releasePlayer()
    }
  }

  private async releasePlayer(): Promise<void> {
    if (this.player !== null) {
      try {
        await this.player.release()
      } catch (e) {
        // ignore
      }
      this.player = null
    }
    this.speaking = false
  }

  async stop(): Promise<void> {
    await this.releasePlayer()
  }

  isSpeaking(): boolean {
    return this.speaking
  }
}
