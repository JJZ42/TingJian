/**
 * 元服务卡片 — 2x2 桌面卡片，一键直达场景识别
 */
@Entry
@Component
struct SceneRecognitionCard {
  @LocalStorageProp('status') status: string = '就绪'
  @LocalStorageProp('statusColor') statusColor: string = '#00C853'
  @LocalStorageProp('hint') hint: string = '点击开始识别'

  build() {
    Stack() {
      Column() {
        Text('👁️')
          .fontSize(28)

        Text('听·见')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1A237E')
          .margin({ top: 4 })

        Text('静态图片提示原型')
          .fontSize(11)
          .fontColor('#666666')
          .margin({ top: 2 })

        Divider()
          .width('80%')
          .height(1)
          .color('#E0E0E0')
          .margin({ top: 8, bottom: 8 })

        Row() {
          Circle({ width: 8, height: 8 })
            .fill(this.statusColor)

          Text(this.status)
            .fontSize(14)
            .fontColor(this.statusColor)
            .fontWeight(FontWeight.Medium)
            .margin({ left: 6 })
        }

        Text(this.hint)
          .fontSize(10)
          .fontColor('#999999')
          .margin({ top: 4 })

        Button('开始识别')
          .fontSize(12)
          .backgroundColor('#1A237E')
          .fontColor('#FFFFFF')
          .borderRadius(16)
          .height(32)
          .padding({ left: 20, right: 20 })
          .margin({ top: 8 })
          .onClick(() => {
            postCardAction(this, {
              action: 'router',
              abilityName: 'EntryAbility',
              params: {
                targetPage: 'pages/RecognitionPage'
              }
            })
          })
      }
      .width('100%')
      .height('100%')
      .padding(12)
      .backgroundColor('#FFFFFF')
      .borderRadius(16)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
  }
}
