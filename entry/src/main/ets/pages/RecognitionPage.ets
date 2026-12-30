import { photoAccessHelper } from '@kit.MediaLibraryKit'
import { image } from '@kit.ImageKit'
import { hilog } from '@kit.PerformanceAnalysisKit'
import { resourceManager } from '@kit.LocalizationKit'
import { common } from '@kit.AbilityKit'
import { fileIo } from '@kit.CoreFileKit'
import { AiEngineService } from '../services/AiEngineService'
import { TtsService } from '../services/TtsService'
import { DistributedService } from '../services/DistributedService'
import { DetectionResult, ResultStatus } from '../model/DetectionResult'
import { SceneType, SceneLabels, DangerLabels, DangerColors, DangerLevel } from '../model/SceneType'

const TAG = 'RecognitionPage'

// 5张Demo测试图文件名
const DEMO_IMAGES: string[] = [
  'demo_sidewalk.png',
  'demo_trafficlight.png',
  'demo_stairs.png',
  'demo_obstacle.png',
  'demo_vehicle.png'
]
const DEMO_LABELS: string[] = ['人行道', '红绿灯路口', '楼梯', '障碍物', '车辆']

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
  @State debugInfo: string = ''
  @State demoIndex: number = -1  // -1 = 非demo模式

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
        // 预览区：Demo模式显示测试图名称
        Column() {
          if (this.demoIndex >= 0) {
            Text('🎬 Demo 演示模式')
              .fontSize(16)
              .fontColor('#1A237E')
              .fontWeight(FontWeight.Bold)
              .margin({ bottom: 8 })
            Text(`测试图片 ${this.demoIndex + 1}/5: ${DEMO_LABELS[this.demoIndex]}`)
              .fontSize(13)
              .fontColor('#666666')
          } else {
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
        }
        .width('90%')
        .height(200)
        .backgroundColor('#F5F5F5')
        .borderRadius(12)
        .justifyContent(FlexAlign.Center)
        .margin({ top: 20 })

        // 按钮区
        Row() {
          Button('🖼️ 相册选图')
            .fontSize(14)
            .backgroundColor('#1A237E')
            .fontColor('#FFFFFF')
            .borderRadius(8)
            .height(44)
            .padding({ left: 16, right: 16 })
            .onClick(() => {
              this.selectFromGallery()
            })

          Button('🎬 Demo 演示')
            .fontSize(14)
            .backgroundColor('#FF6D00')
            .fontColor('#FFFFFF')
            .borderRadius(8)
            .height(44)
            .padding({ left: 16, right: 16 })
            .margin({ left: 10 })
            .onClick(() => {
              this.startDemo()
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .margin({ top: 14 })

        Row() {
          Button('🔄 重置')
            .fontSize(14)
            .backgroundColor('#00C853')
            .fontColor('#FFFFFF')
            .borderRadius(8)
            .height(44)
            .padding({ left: 24, right: 24 })
            .margin({ top: 10 })
            .onClick(() => {
              this.resetResult()
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)

        // 结果卡片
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

            Text(this.debugInfo)
              .fontSize(9)
              .fontColor('#AAAAAA')
              .margin({ top: 2 })
              .maxLines(2)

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
          .margin({ top: 14 })
          .alignItems(HorizontalAlign.Start)
        }

        // 状态指示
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
        .margin({ top: 14 })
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

  /** Demo演示：依次识别5张内置测试图 */
  private async startDemo(): Promise<void> {
    if (this.isProcessing) return
    this.isProcessing = true
    this.aiEngine.reset()
    this.showResult = true

    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext
      const mgr: resourceManager.ResourceManager = ctx.resourceManager

      for (let i: number = 0; i < DEMO_IMAGES.length; i++) {
        this.demoIndex = i
        this.message = `正在识别第${i + 1}/5张：${DEMO_LABELS[i]}...`
        this.ttsStatus = '🔊 识别中...'
        this.vibrateStatus = '📳 就绪'

        // 从rawfile读取图片
        const rawPath: string = `rawfile/${DEMO_IMAGES[i]}`
        const data: Uint8Array = await mgr.getRawFileContent(rawPath)

        // 解码并识别
        const imageSource: image.ImageSource = image.createImageSource(data.buffer)
        const decodeOptions: image.DecodingOptions = {
          desiredPixelFormat: image.PixelMapFormat.RGBA_8888,
          desiredSize: { width: 768, height: 768 }
        }
        const pixelMap: image.PixelMap = await imageSource.createPixelMap(decodeOptions)
        const result: DetectionResult = await this.aiEngine.detect(pixelMap)

        // 更新UI
        this.updateUIWithResult(result)

        pixelMap.release()
        imageSource.release()

        // 每张显示1.5秒
        if (i < DEMO_IMAGES.length - 1) {
          await this.sleep(1500)
        }
      }

      this.message = '✅ Demo 演示完成！共识别5类场景'
      this.ttsStatus = '🔇 演示结束'
      this.demoIndex = -1

    } catch (e) {
      hilog.error(0x0001, TAG, `Demo error: ${JSON.stringify(e)}`)
      this.message = 'Demo 演示失败，请重试'
      this.demoIndex = -1
    } finally {
      this.isProcessing = false
    }
  }

  private sleep(ms: number): Promise<void> {
    return new Promise<void>((resolve: (value: void) => void) => {
      setTimeout(() => { resolve() }, ms)
    })
  }

  private async selectFromGallery(): Promise<void> {
    try {
      this.isProcessing = true
      this.demoIndex = -1
      this.aiEngine.reset()  // 清理 Demo 模式的状态污染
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
      // 用 fileIo 读取文件字节，避免 createImageSource(uri) 在模拟器上解码失败
      const file: fileIo.File = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY)
      const stat: fileIo.Stat = fileIo.statSync(file.fd)
      const buf: ArrayBuffer = new ArrayBuffer(stat.size)
      fileIo.readSync(file.fd, buf)
      fileIo.closeSync(file)

      const imageSource: image.ImageSource = image.createImageSource(buf)
      const decodeOptions: image.DecodingOptions = {
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888,
        desiredSize: { width: 768, height: 768 }
      }
      const pixelMap: image.PixelMap = await imageSource.createPixelMap(decodeOptions)
      const result: DetectionResult = await this.aiEngine.detect(pixelMap)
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
    this.debugInfo = result.debugInfo
    this.showResult = true
    this.isProcessing = false

    // 非 OK 结果不展示场景与分数，只展示拒判/失败原因，也不请求震动
    if (result.status !== ResultStatus.OK) {
      const failed: boolean = result.status === ResultStatus.FAILED
      this.sceneText = failed ? '识别失败' : '证据不足'
      this.dangerText = DangerLabels.get(DangerLevel.UNKNOWN)
      this.dangerColor = DangerColors.get(DangerLevel.UNKNOWN)
      this.confidenceText = '—'
      this.message = result.ttsText !== '' ? result.ttsText : result.reason
      this.ttsStatus = '🔇 未播报'
      this.vibrateStatus = '📳 未请求'
      if (result.ttsText !== '') {
        this.ttsStatus = '🔔 正在请求提示音...'
        this.ttsService.speak(result.ttsText).then((requested: boolean) => {
          this.ttsStatus = requested ? '🔔 已请求提示音' : '⚠️ 提示音未播放'
        })
      }
      return
    }

    const sceneName: string = SceneLabels.get(result.sceneType)
    const dangerName: string = DangerLabels.get(result.dangerLevel)
    const dangerColor: string = DangerColors.get(result.dangerLevel)

    this.sceneText = sceneName
    this.dangerText = dangerName
    this.dangerColor = dangerColor
    this.confidenceText = `${(result.confidence * 100).toFixed(0)}%`

    if (result.ttsText !== '') {
      this.message = result.ttsText
      this.ttsStatus = '🔔 正在请求提示音...'
      this.ttsService.speak(result.ttsText).then((requested: boolean) => {
        this.ttsStatus = requested ? '🔔 已请求提示音（非语音）' : '⚠️ 提示音未播放'
      })
    } else {
      this.message = `图像提示：${sceneName}`
      this.ttsStatus = '🔇 冷却期内不重复提示'
    }

    if (result.shouldVibrate) {
      this.vibrateStatus = '📳 正在请求震动...'
      const intensity: number = result.dangerLevel >= DangerLevel.DANGER ? 255 : 150
      this.distributedService.vibrate(500, intensity).then((requested: boolean) => {
        this.vibrateStatus = requested ? '📳 已请求震动' : '⚠️ 震动请求失败'
      })
    } else {
      this.vibrateStatus = '📳 无需震动'
    }
  }

  private resetResult(): void {
    this.showResult = false
    this.demoIndex = -1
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
