import { photoAccessHelper } from '@kit.MediaLibraryKit'
import { image } from '@kit.ImageKit'
import { hilog } from '@kit.PerformanceAnalysisKit'
import { resourceManager } from '@kit.LocalizationKit'
import { common } from '@kit.AbilityKit'
import { fileIo } from '@kit.CoreFileKit'
import { AiEngineService } from '../services/AiEngineService'
import { TtsService } from '../services/TtsService'
import { DistributedService } from '../services/DistributedService'
import { TaskGuard } from '../services/TaskGuard'
import { DemoReport } from '../services/DemoReport'
import { DetectionResult, ResultStatus } from '../model/DetectionResult'
import { FeedbackState } from '../model/FeedbackState'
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
const DEMO_EXPECTED: SceneType[] = [
  SceneType.SIDEWALK,
  SceneType.TRAFFIC_LIGHT,
  SceneType.STAIRS,
  SceneType.OBSTACLE,
  SceneType.VEHICLE
]
/** 相册图片整文件同步读取的大小上限，超过时拒绝而不是分配超大缓冲 */
const MAX_IMAGE_BYTES: number = 20 * 1024 * 1024

@Entry
@Component
struct RecognitionPage {
  @State message: string = '点击下方按钮开始场景识别'
  @State sceneText: string = '等待识别...'
  @State dangerText: string = '--'
  @State dangerColor: string = '#888888'
  @State ttsStatus: string = '🔇 未启用'
  @State vibrateStatus: string = '📳 就绪'
  @State isProcessing: boolean = false
  @State showResult: boolean = false
  @State confidenceText: string = ''
  @State debugInfo: string = ''
  @State demoIndex: number = -1  // -1 = 非demo模式
  @State demoReportText: string = ''
  @State noticeText: string = ''  // 独立于结果卡的操作/错误提示

  private aiEngine: AiEngineService = new AiEngineService()
  private ttsService: TtsService = new TtsService()
  private distributedService: DistributedService = new DistributedService()
  private taskGuard: TaskGuard = new TaskGuard()
  private demoReport: DemoReport = new DemoReport()
  private feedbackFrameSeq: number = 0

  aboutToAppear(): void {
    this.ttsService.setStateListener((state: FeedbackState): void => {
      this.ttsStatus = this.speechLabel(state)
    })
    this.ttsStatus = this.speechLabel(this.ttsService.getState())
  }

  aboutToDisappear(): void {
    this.taskGuard.cancel()
    this.isProcessing = false
    this.ttsService.shutdown()
    this.distributedService.stopVibrate()
  }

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

      // 内容区可滚动；页脚独立占位，避免长报告/大字体下与结果末行重叠
      Scroll() {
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
            .enabled(!this.isProcessing)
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
            .enabled(!this.isProcessing)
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

        // 操作 / 错误提示独立显示，不依赖结果卡是否出现
        if (this.noticeText !== '') {
          Text(this.noticeText)
            .fontSize(14)
            .fontColor('#B00020')
            .margin({ top: 10 })
            .textAlign(TextAlign.Center)
            .maxLines(3)
        }

        // 结果卡片
        if (this.showResult) {
          Column() {
            Text('识别结果')
              .fontSize(14)
              .fontColor('#666666')
              .margin({ bottom: 8 })

            Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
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

            Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
              Text('🧪 规则提示：')
                .fontSize(16)
                .fontColor('#333333')
              Text(this.dangerText)
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.dangerColor)
            }
            .width('100%')
            .margin({ top: 4 })

            Text(`规则匹配分数：${this.confidenceText}`)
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

            Text('静态图片规则实验 · 非安全评估 · 不得作为行动依据')
              .fontSize(12)
              .fontColor('#555555')
              .margin({ top: 8 })
              .width('100%')
              .textAlign(TextAlign.Center)

            if (this.demoReportText !== '') {
              Text(this.demoReportText)
                .fontSize(12)
                .fontColor('#333333')
                .margin({ top: 8 })
                .width('100%')
            }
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

        // 状态指示：大字体下允许换行，避免窄屏被挤出可视区域
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center, alignItems: ItemAlign.Center }) {
          Text(this.ttsStatus)
            .fontSize(13)
            .fontColor('#666666')
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .backgroundColor('#F0F0F0')
            .borderRadius(16)
            .margin({ left: 6, right: 6, top: 4, bottom: 4 })

          Text(this.vibrateStatus)
            .fontSize(13)
            .fontColor('#666666')
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .backgroundColor('#F0F0F0')
            .borderRadius(16)
            .margin({ left: 6, right: 6, top: 4, bottom: 4 })
        }
        .width('100%')
        .margin({ top: 10 })
        }
        .width('100%')
        .padding({ left: 20, right: 20 })
      }
      .width('100%')
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)

      Text('听·见 · 静态图片规则原型（非安全评估）')
        .fontSize(11)
        .fontColor('#AAAAAA')
        .width('100%')
        .textAlign(TextAlign.Center)
        .margin({ bottom: 12 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FAFAFA')
  }

  /** Demo演示：依次识别5张内置测试图，并按实际结果生成对照报告 */
  private async startDemo(): Promise<void> {
    const token: number = this.taskGuard.tryBegin()
    if (token < 0) return
    this.isProcessing = true
    this.aiEngine.reset()
    this.clearResultView()
    this.demoReport = new DemoReport()
    // 新任务开始前停止上一任务的语音与震动；语音状态由 TtsService 回调更新
    this.ttsService.stop()
    this.distributedService.stopVibrate()

    try {
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext
      const mgr: resourceManager.ResourceManager = ctx.resourceManager

      for (let i: number = 0; i < DEMO_IMAGES.length; i++) {
        if (!this.taskGuard.isActive(token)) return
        this.demoIndex = i
        this.showResult = false
        this.message = `正在识别第${i + 1}/5张：${DEMO_LABELS[i]}...`
        // 新帧开始即让上一帧的震动回执失效，并停止上一帧可能仍在进行的震动
        this.feedbackFrameSeq++
        this.vibrateStatus = '📳 就绪'
        this.distributedService.stopVibrate()

        // 从 rawfile 读取图片：getRawFileContent 路径相对于 resources/rawfile 根目录
        const rawPath: string = DEMO_IMAGES[i]
        const data: Uint8Array = await mgr.getRawFileContent(rawPath)
        if (!this.taskGuard.isActive(token)) return

        // 解码并识别；无论成功失败都释放 PixelMap / ImageSource
        const imageSource: image.ImageSource = image.createImageSource(data.buffer)
        const decodeOptions: image.DecodingOptions = {
          desiredPixelFormat: image.PixelMapFormat.RGBA_8888,
          desiredSize: { width: 768, height: 768 }
        }
        let pixelMap: image.PixelMap | null = null
        let result: DetectionResult = DetectionResult.failed('Demo 识别失败')
        try {
          pixelMap = await imageSource.createPixelMap(decodeOptions)
          if (!this.taskGuard.isActive(token)) return
          result = await this.aiEngine.detect(pixelMap)
        } finally {
          if (pixelMap !== null) pixelMap.release()
          imageSource.release()
        }

        // 任务已被取消 / 覆盖：丢弃结果，不回写 UI
        if (!this.taskGuard.isActive(token)) return
        this.updateUIWithResult(result, token)
        this.demoReport.record(i, DEMO_EXPECTED[i], result)
        this.demoReportText = this.demoReport.reportText()

        // 每张显示1.5秒
        if (i < DEMO_IMAGES.length - 1) {
          await this.sleep(1500)
        }
      }

      if (!this.taskGuard.isActive(token)) return
      this.message = `Demo 演示完成：${this.demoReport.summary()}`
      this.demoReportText = this.demoReport.reportText()
      this.demoIndex = -1

    } catch (e) {
      hilog.error(0x0001, TAG, `Demo error: ${JSON.stringify(e)}`)
      if (this.taskGuard.isActive(token)) {
        this.clearResultView()
        this.showError('Demo 演示失败，请重试')
        // 中止后不得让上一帧的语音 / 震动继续
        this.ttsService.stop()
        this.distributedService.stopVibrate()
      }
    } finally {
      this.taskGuard.finish(token)
      if (!this.taskGuard.isBusy()) {
        this.isProcessing = false
      }
    }
  }

  private sleep(ms: number): Promise<void> {
    return new Promise<void>((resolve: (value: void) => void) => {
      setTimeout(() => { resolve() }, ms)
    })
  }

  private async selectFromGallery(): Promise<void> {
    const token: number = this.taskGuard.tryBegin()
    if (token < 0) return
    this.isProcessing = true
    this.aiEngine.reset()  // 清理 Demo 模式的状态污染
    this.clearResultView()
    this.demoReport = new DemoReport()
    this.ttsService.stop()
    this.distributedService.stopVibrate()
    this.message = '正在打开相册...'
    try {
      const photoPicker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker()
      const result: photoAccessHelper.PhotoSelectResult = await photoPicker.select({
        MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: 1
      })

      // 选择期间被重置 / 取消：丢弃本次结果
      if (!this.taskGuard.isActive(token)) return
      if (result.photoUris.length === 0) {
        this.noticeText = '未选择图片，请重试'
        return
      }

      const uri: string = result.photoUris[0]
      this.message = '正在分析图像...'
      await this.processImage(uri, token)

    } catch (e) {
      hilog.error(0x0001, TAG, `Gallery error: ${JSON.stringify(e)}`)
      if (this.taskGuard.isActive(token)) {
        this.showError('打开相册失败，请确认已授权相册访问权限')
      }
    } finally {
      this.taskGuard.finish(token)
      if (!this.taskGuard.isBusy()) {
        this.isProcessing = false
      }
    }
  }

  private async processImage(uri: string, token: number): Promise<void> {
    let file: fileIo.File | null = null
    let imageSource: image.ImageSource | null = null
    let pixelMap: image.PixelMap | null = null
    try {
      // 用 fileIo 读取文件字节，避免 createImageSource(uri) 在模拟器上解码失败
      file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY)
      const stat: fileIo.Stat = fileIo.statSync(file.fd)
      if (stat.size > MAX_IMAGE_BYTES) {
        fileIo.closeSync(file)
        file = null
        if (this.taskGuard.isActive(token)) {
          this.showError('图片文件过大（上限 20 MB），请换一张较小的图片')
        }
        return
      }
      const buf: ArrayBuffer = new ArrayBuffer(stat.size)
      const readLen: number = fileIo.readSync(file.fd, buf)
      if (readLen <= 0) {
        throw new Error('empty image data')
      }
      const data: ArrayBuffer = readLen === buf.byteLength ? buf : buf.slice(0, readLen)
      fileIo.closeSync(file)
      file = null

      imageSource = image.createImageSource(data)
      const decodeOptions: image.DecodingOptions = {
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888,
        desiredSize: { width: 768, height: 768 }
      }
      pixelMap = await imageSource.createPixelMap(decodeOptions)
      if (!this.taskGuard.isActive(token)) return
      const result: DetectionResult = await this.aiEngine.detect(pixelMap)
      if (!this.taskGuard.isActive(token)) return
      this.updateUIWithResult(result, token)
    } catch (e) {
      hilog.error(0x0001, TAG, `Process error: ${JSON.stringify(e)}`)
      if (this.taskGuard.isActive(token)) {
        this.showError('图像分析失败，请尝试其他图片')
      }
    } finally {
      // 成功 / 失败 / 取消统一清理资源
      if (file !== null) {
        try {
          fileIo.closeSync(file)
        } catch (e) {
          hilog.warn(0x0001, TAG, `Close file failed: ${JSON.stringify(e)}`)
        }
      }
      if (pixelMap !== null) {
        pixelMap.release()
      }
      if (imageSource !== null) {
        imageSource.release()
      }
    }
  }

  private updateUIWithResult(result: DetectionResult, token: number): void {
    const frameId: number = this.feedbackFrameSeq
    this.debugInfo = result.debugInfo
    this.showResult = true

    // 非 OK 结果不展示场景与分数，只展示拒判/失败原因，也不请求震动
    if (result.status !== ResultStatus.OK) {
      const failed: boolean = result.status === ResultStatus.FAILED
      this.sceneText = failed ? '识别失败' : '证据不足'
      this.dangerText = DangerLabels.get(DangerLevel.UNKNOWN)
      this.dangerColor = DangerColors.get(DangerLevel.UNKNOWN)
      this.confidenceText = '—'
      this.message = result.ttsText !== '' ? result.ttsText : result.reason
      this.vibrateStatus = '📳 未请求'
      this.distributedService.stopVibrate()
      if (result.ttsText !== '') {
        // 语音状态只由 TtsService 状态机回调更新，页面不直接写 ttsStatus
        this.ttsService.speak(result.ttsText)
      } else if (failed) {
        // 仅识别失败且无新语音时停止旧提示；证据不足的冷却静默不打断当前朗读
        this.ttsService.stop()
      }
      return
    }

    const sceneName: string = SceneLabels.get(result.sceneType)
    const dangerName: string = DangerLabels.get(result.dangerLevel)
    const dangerColor: string = DangerColors.get(result.dangerLevel)

    this.sceneText = sceneName
    this.dangerText = dangerName
    this.dangerColor = dangerColor
    // 显示为 0–100 分而不是百分比，避免被误认为校准概率
    this.confidenceText = `${(result.confidence * 100).toFixed(0)} 分`

    if (result.ttsText !== '') {
      this.message = result.ttsText
      this.ttsService.speak(result.ttsText)
    } else {
      this.message = `图像提示：${sceneName}（冷却期内不重复朗读）`
    }

    if (result.shouldVibrate) {
      this.vibrateStatus = '📳 正在请求震动...'
      const intensity: number = result.dangerLevel >= DangerLevel.DANGER ? 255 : 150
      this.distributedService.vibrate(500, intensity).then((requested: boolean): void => {
        // 任务令牌 + 帧令牌双重守卫：旧帧的回执不能覆盖新帧
        if (this.taskGuard.isCurrent(token) && frameId === this.feedbackFrameSeq) {
          this.vibrateStatus = requested ? '📳 已请求震动' : '⚠️ 震动请求失败'
        }
      })
    } else {
      this.vibrateStatus = '📳 无需震动'
      this.distributedService.stopVibrate()
    }
  }

  /** 新任务开始或失败时清空上一次结果演示，避免旧场景 / 旧等级继续展示 */
  private clearResultView(): void {
    this.showResult = false
    this.demoIndex = -1
    this.demoReportText = ''
    this.noticeText = ''
    this.sceneText = '等待识别...'
    this.dangerText = '--'
    this.dangerColor = '#888888'
    this.confidenceText = ''
    this.debugInfo = ''
    this.feedbackFrameSeq++
    this.vibrateStatus = '📳 未请求'
  }

  /** 操作 / 错误提示：独立于结果卡显示，首次操作失败也可见 */
  private showError(text: string): void {
    this.noticeText = text
    this.message = text
  }

  /** 语音反馈通道状态 → 状态栏文案 */
  private speechLabel(state: FeedbackState): string {
    switch (state) {
      case FeedbackState.REQUESTED: return '🔊 已请求语音'
      case FeedbackState.PLAYING: return '🔊 语音播放中'
      case FeedbackState.STOPPING: return '🔇 正在停止语音'
      case FeedbackState.COMPLETED: return '🔇 语音已播完'
      case FeedbackState.STOPPED: return '🔇 语音已停止'
      case FeedbackState.STOP_UNCONFIRMED: return '⚠️ 停止未确认'
      case FeedbackState.UNCONFIRMED: return '⚠️ 语音状态未确认'
      case FeedbackState.FAILED: return '⚠️ 语音播放失败'
      case FeedbackState.IDLE: return '🔇 未启用'
      default: return '🔇 未启用'
    }
  }

  private resetResult(): void {
    // 取消在途任务：旧令牌立即失效，任何后续异步回调不再能写 UI
    this.taskGuard.cancel()
    this.isProcessing = false
    this.demoReport = new DemoReport()
    this.clearResultView()
    this.message = '点击下方按钮开始场景识别'
    this.ttsService.stop()
    this.distributedService.stopVibrate()
    this.aiEngine.reset()
  }
}
