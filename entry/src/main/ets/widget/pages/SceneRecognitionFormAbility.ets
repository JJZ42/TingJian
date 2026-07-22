import { formBindingData, FormExtensionAbility } from '@kit.FormKit'
import { Want } from '@kit.AbilityKit'
import { hilog } from '@kit.PerformanceAnalysisKit'

const TAG = 'SceneRecognitionFormAbility'

export default class SceneRecognitionFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    hilog.info(0x0001, TAG, 'onAddForm')
    const dataMap: Map<string, string> = new Map()
    dataMap.set('status', '就绪')
    dataMap.set('statusColor', '#00C853')
    dataMap.set('hint', '点击开始识别')
    const obj: Record<string, string> = {}
    dataMap.forEach((value: string, key: string) => {
      obj[key] = value
    })
    return formBindingData.createFormBindingData(obj)
  }

  onCastToNormalForm(formId: string): void {
    hilog.info(0x0001, TAG, `onCastToNormalForm: ${formId}`)
  }

  onUpdateForm(formId: string): void {
    hilog.info(0x0001, TAG, `onUpdateForm: ${formId}`)
  }

  onChangeFormVisibility(newStatus: Record<string, number>): void {
    hilog.info(0x0001, TAG, 'onChangeFormVisibility')
  }

  onFormEvent(formId: string, message: string): void {
    hilog.info(0x0001, TAG, `onFormEvent: ${formId}, ${message}`)
  }

  onRemoveForm(formId: string): void {
    hilog.info(0x0001, TAG, `onRemoveForm: ${formId}`)
  }
}
