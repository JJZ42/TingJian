import { media } from '@kit.MediaKit'
import { hilog } from '@kit.PerformanceAnalysisKit'

const TAG = 'TtsService'

/**
 * 语音播报服务 —— 当前实际播放的是系统提示音（system://notification_default），
 * 并不是把文案转成语音；接口返回「本次是否成功发起播放请求」，失败不再被静默吞掉。
 * 后续接入系统 TTS 后保持 speak(text) 签名不变。
 */
export class TtsService {
  private player: media.AVPlayer | null = null
  private speaking: boolean = false

  /** @returns true 表示播放器已成功 play()（提示音），false 表示未发起或发起失败 */
  async speak(text: string): Promise<boolean> {
    if (text === '' || this.speaking) {
      return false
    }
    try {
      this.speaking = true
      hilog.info(0x0001, TAG, `TTS: ${text}`)
      return await this.playNotificationSound()
    } catch (e) {
      hilog.error(0x0001, TAG, `Audio error: ${JSON.stringify(e)}`)
      return false
    } finally {
      this.speaking = false
    }
  }

  private async playNotificationSound(): Promise<boolean> {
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
      return true
    } catch (e) {
      hilog.error(0x0001, TAG, `Play sound error: ${JSON.stringify(e)}`)
      await this.releasePlayer()
      return false
    }
  }

  private async releasePlayer(): Promise<void> {
    if (this.player !== null) {
      try {
        await this.player.release()
      } catch (e) {
        hilog.error(0x0001, TAG, `Release error: ${JSON.stringify(e)}`)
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
