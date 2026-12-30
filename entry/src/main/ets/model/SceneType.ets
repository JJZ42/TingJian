/**
 * 场景类型枚举 — 5类关键场景
 */
export enum SceneType {
  SIDEWALK = 'sidewalk',
  TRAFFIC_LIGHT = 'traffic_light',
  STAIRS = 'stairs',
  OBSTACLE = 'obstacle',
  VEHICLE = 'vehicle',
  UNKNOWN = 'unknown'
}

export enum DangerLevel {
  UNKNOWN = -1,
  SAFE = 0,
  CAUTION = 1,
  WARNING = 2,
  DANGER = 3
}

export class SceneLabels {
  static get(type: SceneType): string {
    switch (type) {
      case SceneType.SIDEWALK: return '人行道'
      case SceneType.TRAFFIC_LIGHT: return '红绿灯路口'
      case SceneType.STAIRS: return '楼梯'
      case SceneType.OBSTACLE: return '障碍物'
      case SceneType.VEHICLE: return '车辆'
      default: return '未知场景'
    }
  }
}

export class DangerLabels {
  static get(level: DangerLevel): string {
    switch (level) {
      // 文案只描述规则命中结果，不冒充真实世界的安全/风险结论
      case DangerLevel.SAFE: return '未命中高风险规则'
      case DangerLevel.CAUTION: return '命中注意规则'
      case DangerLevel.WARNING: return '命中警告规则'
      case DangerLevel.DANGER: return '命中危险规则'
      case DangerLevel.UNKNOWN: return '未评估'
      default: return '未评估'
    }
  }
}

export class DangerColors {
  static get(level: DangerLevel): string {
    switch (level) {
      // 深色文字保证白底对比度，颜色只做辅助标记
      case DangerLevel.SAFE: return '#1B5E20'
      case DangerLevel.CAUTION: return '#8A6D00'
      case DangerLevel.WARNING: return '#B34700'
      case DangerLevel.DANGER: return '#B71C1C'
      case DangerLevel.UNKNOWN: return '#555555'
      default: return '#555555'
    }
  }
}

export class SceneDefaultDanger {
  static get(type: SceneType): DangerLevel {
    switch (type) {
      case SceneType.SIDEWALK: return DangerLevel.SAFE
      case SceneType.TRAFFIC_LIGHT: return DangerLevel.CAUTION
      case SceneType.STAIRS: return DangerLevel.DANGER
      case SceneType.OBSTACLE: return DangerLevel.WARNING
      case SceneType.VEHICLE: return DangerLevel.DANGER
      case SceneType.UNKNOWN: return DangerLevel.UNKNOWN
      default: return DangerLevel.UNKNOWN
    }
  }
}
