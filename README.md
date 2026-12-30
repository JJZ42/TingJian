# 👁️ 「听·见」— 视障人士场景识别助手

> 用端侧 AI 为 1730 万视障人士装上一双眼睛  
> 2026 中国高校计算机大赛 · 人工智能创意赛（鸿蒙赛道）· 应用创新赛道

---

## 🎯 一句话

「听·见」是鸿蒙端的离线场景提示原型：用图像特征识别人行道、红绿灯路口、楼梯、障碍物、车辆 5 类场景，给出风险提示、提示音与震动。当前输出只是静态图片提示，不是通行建议。

---

## 🧠 架构

```
📷 相册选图 / 🎬 Demo 模式
         ↓
   AiEngineService（门面，可切换引擎）
         ↓  SceneEngine 接口
  RuleSceneEngine ✅           模型引擎 📋
  (RuleEngine 特征提取 +      (实现同一接口后接入，
   SceneClassifier 判定 +       MindSpore Lite 复赛规划)
   ResultDedup 冷却去重)
         ↓
  DetectionResult：status(ok / 证据不足 / 失败)
  + 场景 + 风险等级(含未评估) + 原因 + 引擎标识
    ┌───────┼───────┐
 🔔 提示音  📳 震动  ⌚ 手表协同📋
```

---

## ✨ 核心功能

| 功能 | 说明 |
|------|------|
| 🔍 **5 类场景识别** | 人行道 · 红绿灯路口 · 楼梯 · 障碍物 · 车辆 |
| ⚠️ **风险提示分级** | 低风险 → 注意 → 警告 → 危险；证据不足时显示「未评估」 |
| 🛡️ **证据不足拒判** | 过暗、过曝、纯色或特征贴阈值时输出「证据不足」，不猜场景、不震动 |
| 🔔 **提示音 + 屏幕文案** | 当前播放系统提示音并显示文案，尚未接入文案转语音的 TTS |
| 📳 **震动反馈** | 危险场景手机震动，高危场景双重提醒 |
| 🎬 **Demo 演示** | 5 张内置测试图，一键循环展示五类场景 |
| 🃏 **元服务卡片** | 2×2 桌面卡片，一键直达识别功能 |

---

## 🛠 技术栈

| 层 | 技术 |
|----|------|
| 开发框架 | **HarmonyOS Stage 模型 + ArkTS + ArkUI** |
| SDK | HarmonyOS 6.1.1 (API 24) |
| IDE | DevEco Studio 6.1.1 |
| 识别引擎 | 像素级规则引擎（RuleSceneEngine：亮度分布 / 梯度边缘检测 / 肤色检测 / RGB 通道分析），`SceneEngine` 接口可扩展 |
| 语音 | @kit.MediaKit 系统提示音（非 TTS 语音合成） |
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
│   │   │   ├── SceneEngine.ets       # 可插拔识别引擎接口
│   │   │   ├── RuleSceneEngine.ets   # 规则引擎实现（特征→判定→去重）
│   │   │   ├── RuleEngine.ets        # PixelMap 适配层（读取失败显式抛出）
│   │   │   ├── FeatureExtractor.ets  # 纯像素特征提取（可离线单测）
│   │   │   ├── SceneClassifier.ets   # 规则判定 + 低信息门控 + 阈值裕度门控
│   │   │   ├── ResultDedup.ets       # 同一事件冷却去重（可打断）
│   │   │   ├── AiEngineService.ets   # 识别门面（当前默认 RuleSceneEngine）
│   │   │   ├── TtsService.ets        # 提示音（返回是否成功发起播放）
│   │   │   └── DistributedService.ets # 震动反馈（返回是否成功发起请求）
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

| 图 | 场景 | 风险等级 |
|----|------|---------|
| demo_sidewalk.png | 🟢 人行道 | 低风险 |
| demo_trafficlight.png | 🟡 红绿灯路口 | 注意 |
| demo_stairs.png | 🔴 楼梯 | 危险 |
| demo_obstacle.png | 🟠 障碍物 | 警告 |
| demo_vehicle.png | 🔴 车辆 | 危险 |

无需相机、相册、网络，适合竞赛现场演示。

---

## 🛡️ 不确定性与安全边界（2026-12-29 升级）

- **结果状态**：`DetectionResult.status` 区分 `ok` / `insufficient`（证据不足）/ `failed`（读取或引擎失败）；`reason` 记录原因，`source` 记录引擎标识。
- **未评估**：`DangerLevel.UNKNOWN = -1`，未知场景默认映射为未评估而不是安全；非 `ok` 结果不展示分数、不震动。
- **不承诺通行**：提示文案改为「图片中可能包含…，结果仅供参考，不代表通行建议」，不再出现「可以安全通行 / 请谨慎通过 / 请小心绕行 / 请立即停止」。
- **失败与识别分离**：读像素异常或尺寸非法时 `RuleEngine` 抛出，`RuleSceneEngine` 转为 `failed` 结果；全零特征不再进入分类器。
- **低信息门控**：亮度标准差 < 1 且边缘密度 < 0.001 的纯色 / 极暗 / 过曝画面直接拒判。
- **阈值裕度门控**：每个阈值判断要求至少 10% 的相对裕度，贴边即视为不稳；整棵规则树都不稳时拒判。红绿灯样图 RGB×0.8 由「人行道·安全·79%」改为「证据不足」；×1.2 由「楼梯·危险·56%」改为「红绿灯路口·注意·66%」。代价是部分贴边输入（如车辆样图 ×1.2）也会拒判，这是有意的保守取舍。
- **去重修复**：去重从 `SceneClassifier` 拆到 `ResultDedup`；同一事件（状态 + 场景 + 风险等级）在 2000 ms 冷却期内只提示一次，后续帧返回静默副本；场景变化或风险升级立即提示。
- **反馈状态**：`TtsService.speak` 与 `DistributedService.vibrate` 返回是否成功发起请求，页面显示「已请求提示音（非语音）」「已请求震动」或失败提示，不再用 600 ms 定时器伪造「已震动」。
- **测试**：新增 hypium 本地单测 19 项（`FeatureExtractor` 4、`SceneClassifier` 8、`ResultDedup` 7）；纯逻辑部分已在 Node 24 下用等价断言复跑通过，五张基准图仍为 5/5。

### 仍未解决（如实声明）

- 未接入任何端侧模型，规则树仍是启发式原型；五张基准图来自同一组合成样本，不能作为准确率证据。
- 三段灰带（200/150/100）仍会被判为「红绿灯路口·注意」；更多亮度 / 尺度变体会拒判或误判，需要用独立数据验证。
- 真机编译、渲染、读屏、真实声音 / 振动尚未验证；Demo 结算语仍固定为「共识别5类场景」，取消 / 互斥与错误可见性等 P1 项尚未处理。

---

## 🚀 快速开始

```bash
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
