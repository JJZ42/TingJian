import { photoAccessHelper } from '@kit.MediaLibraryKit'
import { image } from '@kit.ImageKit'
import { hilog } from '@kit.PerformanceAnalysisKit'
import { AiEngineService } from '../services/AiEngineService'
import { TtsService } from '../services/TtsService'
import { DistributedService } from '../services/DistributedService'
import { DetectionResult } from '../model/DetectionResult'
import { SceneType, SceneLabels, DangerLabels, DangerColors, DangerLevel } from '../model/SceneType'

const TAG = 'RecognitionPage'

@Entry
@Component
struct RecognitionPage {
  @State message: string = '点击下方按钮开始场景识别'
  @State sceneText: string = '等待识别...'
  @State dangerText: string = '--'
  @State dangerColor: string = '#888888'
  @State ttsStatus: string = '🔇 就绪'
  @State vibrateStatus: string = '📳 就绪'
  @State isProcessing: boolean = false
  @State showResult: boolean = false
  @State confidenceText: string = ''

  private aiEngine: AiEngineService = new AiEngineService()
  private ttsService: TtsService = new TtsService()
  private distributedService: DistributedService = new DistributedService()

  build() {
    Column() {
      Row() {
        Text('听·见')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
      }
      .width('100%')
      .height(56)
      .backgroundColor('#1A237E')
      .justifyContent(FlexAlign.Center)
      .padding({ left: 16, right: 16 })

      Column() {
        Column() {
          Image($r('app.media.startIcon'))
            .width(120)
            .height(120)
            .objectFit(ImageFit.Contain)
            .opacity(0.3)

          Text('📷 相机预览区')
            .fontSize(18)
            .fontColor('#999999')
            .margin({ top: 12 })

          Text('（当前版本使用相册选图模式）')
            .fontSize(12)
            .fontColor('#BBBBBB')
            .margin({ top: 4 })
        }
        .width('90%')
        .height(200)
        .backgroundColor('#F5F5F5')
        .borderRadius(12)
        .justifyContent(FlexAlign.Center)
        .margin({ top: 20 })

        Row() {
          Button('🖼️ 相册选图')
            .fontSize(16)
            .backgroundColor('#1A237E')
            .fontColor('#FFFFFF')
            .borderRadius(8)
            .height(48)
            .padding({ left: 24, right: 24 })
            .onClick(() => {
              this.selectFromGallery()
            })

          Button('🔄 重新识别')
            .fontSize(16)
            .backgroundColor('#00C853')
            .fontColor('#FFFFFF')
            .borderRadius(8)
            .height(48)
            .padding({ left: 24, right: 24 })
            .margin({ left: 16 })
            .onClick(() => {
              this.resetResult()
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .margin({ top: 20 })

        if (this.showResult) {
          Column() {
            Text('识别结果')
              .fontSize(14)
              .fontColor('#666666')
              .margin({ bottom: 8 })

            Row() {
              Text('🟢 场景：')
                .fontSize(16)
                .fontColor('#333333')
              Text(this.sceneText)
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor('#1A237E')
            }
            .width('100%')
            .margin({ top: 4 })

            Row() {
              Text('🛡️ 危险等级：')
                .fontSize(16)
                .fontColor('#333333')
              Text(this.dangerText)
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.dangerColor)
            }
            .width('100%')
            .margin({ top: 4 })

            Text(`置信度：${this.confidenceText}`)
              .fontSize(12)
              .fontColor('#999999')
              .margin({ top: 4 })

            Text(this.message)
              .fontSize(14)
              .fontColor('#555555')
              .margin({ top: 8 })
              .textAlign(TextAlign.Center)
              .maxLines(3)
          }
          .width('90%')
          .padding(16)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
          .shadow({
            radius: 8,
            color: '#00000020',
            offsetX: 0,
            offsetY: 2
          })
          .margin({ top: 20 })
          .alignItems(HorizontalAlign.Start)
        }

        Row() {
          Text(this.ttsStatus)
            .fontSize(13)
            .fontColor('#666666')
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .backgroundColor('#F0F0F0')
            .borderRadius(16)

          Text(this.vibrateStatus)
            .fontSize(13)
            .fontColor('#666666')
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .backgroundColor('#F0F0F0')
            .borderRadius(16)
            .margin({ left: 12 })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .margin({ top: 20 })
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 20, right: 20 })

      Text('听·见 — 用AI为视障人士装上一双眼睛')
        .fontSize(11)
        .fontColor('#AAAAAA')
        .margin({ bottom: 12 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FAFAFA')
  }

  private async selectFromGallery(): Promise<void> {
    try {
      this.isProcessing = true
      this.message = '正在打开相册...'

      const photoPicker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker()
      const result: photoAccessHelper.PhotoSelectResult = await photoPicker.select({
        MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: 1
      })

      if (result.photoUris.length === 0) {
        this.message = '未选择图片，请重试'
        this.isProcessing = false
        return
      }

      const uri: string = result.photoUris[0]
      this.message = '正在分析图像...'
      await this.processImage(uri)

    } catch (e) {
      hilog.error(0x0001, TAG, `Gallery error: ${JSON.stringify(e)}`)
      this.message = '打开相册失败，请确认已授权相册访问权限'
      this.isProcessing = false
    }
  }

  private async processImage(uri: string): Promise<void> {
    try {
      const imageSource: image.ImageSource = image.createImageSource(uri)
      const decodeOptions: image.DecodingOptions = {
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888,
        desiredSize: { width: 512, height: 512 }
      }
      const pixelMap: image.PixelMap = await imageSource.createPixelMap(decodeOptions)

      const result: DetectionResult = this.aiEngine.detect(pixelMap)

      this.updateUIWithResult(result)

      pixelMap.release()
      imageSource.release()

    } catch (e) {
      hilog.error(0x0001, TAG, `Process error: ${JSON.stringify(e)}`)
      this.message = '图像分析失败，请尝试其他图片'
      this.isProcessing = false
    }
  }

  private updateUIWithResult(result: DetectionResult): void {
    const sceneName: string = SceneLabels.get(result.sceneType)
    const dangerName: string = DangerLabels.get(result.dangerLevel)
    const dangerColor: string = DangerColors.get(result.dangerLevel)

    this.sceneText = sceneName
    this.dangerText = dangerName
    this.dangerColor = dangerColor
    this.confidenceText = `${(result.confidence * 100).toFixed(0)}%`
    this.showResult = true
    this.isProcessing = false

    if (result.ttsText !== '') {
      this.message = result.ttsText
      this.ttsStatus = '🔊 语音播报中...'
      this.ttsService.speak(result.ttsText).then(() => {
        this.ttsStatus = '🔇 已播报'
      })
    } else {
      this.message = `已识别：${sceneName}`
      this.ttsStatus = '🔇 就绪'
    }

    if (result.shouldVibrate) {
      this.vibrateStatus = '📳 震动中...'
      const intensity: number = result.dangerLevel >= DangerLevel.DANGER ? 255 : 150
      this.distributedService.vibrate(500, intensity)
      setTimeout(() => {
        this.vibrateStatus = '📳 已震动'
      }, 600)
    } else {
      this.vibrateStatus = '📳 无需震动'
    }
  }

  private resetResult(): void {
    this.showResult = false
    this.sceneText = '等待识别...'
    this.dangerText = '--'
    this.dangerColor = '#888888'
    this.confidenceText = ''
    this.message = '点击下方按钮开始场景识别'
    this.ttsStatus = '🔇 就绪'
    this.vibrateStatus = '📳 就绪'
    this.aiEngine.reset()
  }
}
