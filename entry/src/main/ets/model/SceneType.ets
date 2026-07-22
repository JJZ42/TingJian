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
      case DangerLevel.SAFE: return '安全'
      case DangerLevel.CAUTION: return '注意'
      case DangerLevel.WARNING: return '警告'
      case DangerLevel.DANGER: return '危险'
      default: return '未知'
    }
  }
}

export class DangerColors {
  static get(level: DangerLevel): string {
    switch (level) {
      case DangerLevel.SAFE: return '#00C853'
      case DangerLevel.CAUTION: return '#FFAB00'
      case DangerLevel.WARNING: return '#FF6D00'
      case DangerLevel.DANGER: return '#D50000'
      default: return '#888888'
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
      default: return DangerLevel.SAFE
    }
  }
}
