import { UIAbility, Want, AbilityConstant } from '@kit.AbilityKit'
import { window } from '@kit.ArkUI'
import { hilog } from '@kit.PerformanceAnalysisKit'

const TAG = 'EntryAbility'

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x0001, TAG, 'EntryAbility onCreate')
  }

  onDestroy(): void {
    hilog.info(0x0001, TAG, 'EntryAbility onDestroy')
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(0x0001, TAG, 'onWindowStageCreate')
    windowStage.loadContent('pages/RecognitionPage', (err) => {
      if (err.code !== 0) {
        hilog.error(0x0001, TAG, `Failed to load content: ${JSON.stringify(err)}`)
        return
      }
      hilog.info(0x0001, TAG, 'Content loaded')
    })
  }

  onWindowStageDestroy(): void {
    hilog.info(0x0001, TAG, 'onWindowStageDestroy')
  }

  onForeground(): void {
    hilog.info(0x0001, TAG, 'onForeground')
  }

  onBackground(): void {
    hilog.info(0x0001, TAG, 'onBackground')
  }
}
