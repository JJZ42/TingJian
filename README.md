# 👁️ 「听·见」— 视障人士场景识别助手

> 用端侧 AI 为 1730 万视障人士装上一双眼睛  
> 2026 中国高校计算机大赛 · 人工智能创意赛（鸿蒙赛道）· 应用创新赛道

---

## 🎯 一句话

「听·见」用端侧 AI 识别红绿灯和障碍物，语音播报加震动，做视障人士的眼睛。

---

## 🧠 架构

```
📷 相册选图 / 🎬 Demo 模式
         ↓
   AiEngineService（统一识别接口）
    ┌───────┴───────┐
 规则引擎 ✅     AI引擎 📋
 (亮度/边缘/    (MindSpore Lite
  肤色/颜色)      复赛规划)
    └───────┬───────┘
         ↓
  SceneClassifier
  场景分类 + 危险分级 + 语义去重
    ┌───────┼───────┐
 🔊 语音播报  📳 震动  ⌚ 手表协同📋
```

---

## ✨ 核心功能

| 功能 | 说明 |
|------|------|
| 🔍 **5 类场景识别** | 人行道 · 红绿灯路口 · 楼梯 · 障碍物 · 车辆 |
| ⚠️ **4 级危险评估** | 🟢 安全 → 🟡 注意 → 🟠 警告 → 🔴 危险 |
| 🔊 **语音播报** | 识别结果实时语音提示 + 屏幕文案 |
| 📳 **震动反馈** | 危险场景手机震动，高危场景双重提醒 |
| 🎬 **Demo 演示** | 5 张内置测试图，一键循环展示全部识别能力 |
| 🃏 **元服务卡片** | 2×2 桌面卡片，一键直达识别功能 |

---

## 🛠 技术栈

| 层 | 技术 |
|----|------|
| 开发框架 | **HarmonyOS Stage 模型 + ArkTS + ArkUI** |
| SDK | HarmonyOS 6.1.1 (API 24) |
| IDE | DevEco Studio 6.1.1 |
| 识别引擎 | 像素级规则引擎（亮度分布 / 梯度边缘检测 / 肤色检测 / RGB 通道分析） |
| 语音 | @kit.MediaKit 音效反馈 |
| 震动 | @kit.SensorServiceKit |
| 卡片 | @kit.FormKit Form Extension |
| 版本管理 | Git + GitHub |

---

## 📂 项目结构

```
TingJian2/
├── AppScope/                    # 应用全局配置
├── entry/src/main/
│   ├── ets/
│   │   ├── model/               # 数据模型
│   │   │   ├── SceneType.ets        # 场景枚举 + 危险等级 + 颜色映射
│   │   │   └── DetectionResult.ets  # 识别结果 + 图像特征
│   │   ├── services/            # 引擎 + 服务层
│   │   │   ├── RuleEngine.ets       # 像素级特征提取（核心）
│   │   │   ├── SceneClassifier.ets  # 5规则分类 + 去重 + 分级
│   │   │   ├── AiEngineService.ets  # 统一识别接口
│   │   │   ├── TtsService.ets       # 语音播报
│   │   │   └── DistributedService.ets # 震动反馈
│   │   ├── pages/               # UI 页面
│   │   │   └── RecognitionPage.ets  # 主页面（相册 + Demo 模式）
│   │   ├── entryability/        # 应用入口
│   │   └── widget/pages/        # 元服务卡片
│   ├── resources/
│   │   ├── rawfile/             # Demo 测试图
│   │   │   ├── demo_sidewalk.png
│   │   │   ├── demo_trafficlight.png
│   │   │   ├── demo_stairs.png
│   │   │   ├── demo_obstacle.png
│   │   │   └── demo_vehicle.png
│   │   └── base/
│   │       ├── element/         # 字符串 / 颜色资源
│   │       └── profile/         # 页面路由 / 卡片配置
│   └── module.json5             # 模块配置（权限 / Ability）
└── build-profile.json5          # SDK 6.1.1(24)
```

---

## 🎬 Demo 模式

**模拟器无相机？没关系。**

内置 5 张合成测试图，点击 🎬 Demo 演示 按钮自动循环识别：

| 图 | 场景 | 危险等级 |
|----|------|---------|
| demo_sidewalk.png | 🟢 人行道 | 安全 |
| demo_trafficlight.png | 🟡 红绿灯路口 | 注意 |
| demo_stairs.png | 🔴 楼梯 | 危险 |
| demo_obstacle.png | 🟠 障碍物 | 警告 |
| demo_vehicle.png | 🔴 车辆 | 危险 |

无需相机、相册、网络，适合竞赛现场演示。

---

## 🚀 快速开始

```
git clone https://github.com/JJZ42/TingJian.git
# 用 DevEco Studio 6.1.1 打开 → Sync → Ctrl+F9 → ▶ Run → 🎬 Demo 演示
```

---

## 👥 团队

| 成员 | 角色 | 负责 |
|------|------|------|
| **卢镇霆** | 队长 | 项目架构设计、ArkTS 框架搭建、AI 引擎接口规划 |
| **蒋君泽** | 队员 | 规则引擎算法、多模态交互、Demo 系统、元服务卡片、Git 管理 |

指导教师：**任斌**（长春工程学院 计算机技术与工程学院 教授）

---

## 🗺 路线图

| 阶段 | 内容 |
|------|------|
| ✅ **初赛** | 规则引擎 + 5 类场景 + Demo 模式 + 元服务卡片 |
| 📋 **复赛** | MindSpore Lite 端侧模型接入（20+ 场景）、真机适配、真 TTS 语音 |
| 🎯 **决赛** | 手表协同震动、OCR 路牌/门牌识别、视障用户实测 |

---

## 📄 许可证

MIT License — 仅供竞赛和学习用途。
