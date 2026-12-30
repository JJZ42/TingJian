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
| 🔊 **语音朗读** | CoreSpeechKit 离线文本转语音朗读提示文案；状态栏显示 未启用 / 已请求 / 播放中 / 已播完 / 已停止 / 失败 |
| 📳 **震动反馈** | 危险场景手机震动，高危场景双重提醒 |
| 🎬 **Demo 演示** | 5 张内置测试图循环识别，按实际结果输出对照表与命中统计 |
| 🃏 **元服务卡片** | 2×2 桌面卡片，一键直达识别功能 |

---

## 🛠 技术栈

| 层 | 技术 |
|----|------|
| 开发框架 | **HarmonyOS Stage 模型 + ArkTS + ArkUI** |
| SDK | HarmonyOS 6.1.1 (API 24) |
| IDE | DevEco Studio 6.1.1 |
| 识别引擎 | 像素级规则引擎（RuleSceneEngine：亮度分布 / 梯度边缘检测 / 肤色检测 / RGB 通道分析），`SceneEngine` 接口可扩展 |
| 语音 | @kit.CoreSpeechKit textToSpeech（离线中文 TTS，需真机；模拟器不支持） |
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
│   │   │   ├── DetectionResult.ets  # 识别结果 + 图像特征
│   │   │   └── FeedbackState.ets    # 语音反馈通道状态机
│   │   ├── services/            # 引擎 + 服务层
│   │   │   ├── SceneEngine.ets       # 可插拔识别引擎接口
│   │   │   ├── RuleSceneEngine.ets   # 规则引擎实现（特征→判定→去重）
│   │   │   ├── RuleEngine.ets        # PixelMap 适配层（读取失败显式抛出）
│   │   │   ├── FeatureExtractor.ets  # 纯像素特征提取（可离线单测）
│   │   │   ├── SceneClassifier.ets   # 规则判定 + 低信息门控 + 阈值裕度门控
│   │   │   ├── ResultDedup.ets       # 同一事件冷却去重（可打断）
│   │   │   ├── TaskGuard.ets         # 单飞任务令牌（取消 / 互斥 / 防旧回调回写）
│   │   │   ├── DemoReport.ets        # Demo 期望 vs 实测对照统计
│   │   │   ├── AiEngineService.ets   # 识别门面（当前默认 RuleSceneEngine）
│   │   │   ├── TtsService.ets        # CoreSpeechKit 离线 TTS（状态驱动）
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

每次识别结果都会与期望场景逐项比对，结束时显示「处理张数 / 命中张数 / 实测类别数」；拒判和失败不算命中，也不计入识别出的类别。

---

## 🛡️ 不确定性与安全边界（2026-12-29 升级）

- **结果状态**：`DetectionResult.status` 区分 `ok` / `insufficient`（证据不足）/ `failed`（读取或引擎失败）；`reason` 记录原因，`source` 记录引擎标识。
- **未评估**：`DangerLevel.UNKNOWN = -1`，未知场景默认映射为未评估而不是安全；非 `ok` 结果不展示分数、不震动。
- **不承诺通行**：提示文案改为「图片中可能包含…，结果仅供参考，不代表通行建议」，不再出现「可以安全通行 / 请谨慎通过 / 请小心绕行 / 请立即停止」。
- **失败与识别分离**：读像素异常或尺寸非法时 `RuleEngine` 抛出，`RuleSceneEngine` 转为 `failed` 结果；全零特征不再进入分类器。
- **低信息门控**：亮度标准差 < 1 且边缘密度 < 0.001 的纯色 / 极暗 / 过曝画面直接拒判。
- **阈值裕度门控**：每个阈值判断要求至少 10% 的相对裕度，贴边即视为不稳；整棵规则树都不稳时拒判。红绿灯样图 RGB×0.8 由「人行道·安全·79%」改为「证据不足」；×1.2 由「楼梯·危险·56%」改为「红绿灯路口·注意·66%」。代价是部分贴边输入（如车辆样图 ×1.2）也会拒判，这是有意的保守取舍。
- **去重修复**：去重从 `SceneClassifier` 拆到 `ResultDedup`；同一事件（状态 + 场景 + 风险等级）在 2000 ms 冷却期内只提示一次，后续帧返回静默副本；场景变化或风险升级立即提示。
- **反馈状态**：`TtsService` 接入 CoreSpeechKit 离线 TTS，`FeedbackTracker` 区分 未启用 / 已请求 / 播放中 / 已完成 / 已停止 / 失败；`DistributedService.vibrate` 返回是否成功发起请求。状态栏不再用 600 ms 定时器伪造「已震动」。
- **测试**：新增 hypium 本地单测 35 项（`FeatureExtractor` 4、`SceneClassifier` 8、`ResultDedup` 7、`TaskGuard` 5、`DemoReport` 4、`FeedbackTracker` 7）；纯逻辑部分已在 Node 24 下用等价断言复跑通过，五张基准图仍为 5/5。

### 任务状态与 Demo 对照（2026-12-29 第二批）

- **单飞任务守卫**：`TaskGuard` 让相册与 Demo 共用同一互斥状态（运行中按钮禁用，重置始终可用）；每次开始或取消都会推进令牌，异步回调只有令牌仍最新时才允许写 UI。
- **取消与重置**：重置立刻令在途任务失效；Demo 循环在每次 `await` 之后检查令牌，取消后不再继续下一帧、不再更新结果卡，并停止提示音与震动（已在执行中的一次异步操作会自然结束，但结果被丢弃）。
- **资源清理**：Demo 每帧的 `PixelMap` / `ImageSource` 用 `finally` 释放；相册路径检查实际读取字节数，文件句柄、`ImageSource`、`PixelMap` 统一在 `finally` 中清理。
- **Demo 对照**：`DemoReport` 记录每条「期望 → 实测」与是否命中，结束语改为实际统计，不再固定宣称「共识别 5 类场景」。
- **错误可见**：打开相册失败、分析失败、Demo 失败通过独立的提示文本显示，不再依赖结果卡是否出现；首次操作失败也可见。
- **回调守卫**：语音状态由 `FeedbackTracker` 按 requestId 过滤，旧请求回调不影响新请求；震动回调只在任务令牌仍最新时更新状态文本。

### 语音反馈通道（2026-12-29 第三批）

- **真 TTS 接入**：`TtsService` 改用 `@kit.CoreSpeechKit` 的 `textToSpeech.createEngine`（`online: 1` 离线模式），优先音色 `person: 13`（聆小珊），失败时回退 `person: 0`；`speak()` 提交离线合成与播报。
- **状态机驱动**：`FeedbackTracker` 把 `onStart → PLAYING`、`onComplete(type=1) → COMPLETED`、`onStop → STOPPED`、`onError → FAILED` 映射为显式状态；`onComplete(type=0)` 只代表合成结束，不提前报「已完成」。
- **请求隔离**：每次朗读生成带时间戳与序号的 requestId，状态机只接受当前 requestId 的回调；取消 / 重置立即进入 STOPPED，终态回调被忽略。
- **抢占与引擎复用**：新的 `speak()` 会使旧请求立即失效，并以 `queueMode: 1` 抢占播报（实时提示以最新为准）；并发请求共享同一次引擎创建（`engineTask`），页面销毁后到期的引擎会被主动释放，避免重复实例。
- **生命周期**：页面 `aboutToAppear` 注册状态监听，`aboutToDisappear` 取消任务、释放 TTS 引擎、停止震动。
- **平台限制**：CoreSpeechKit 的 TTS 当前不支持模拟器，引擎创建失败会显示「语音播放失败」；真实朗读效果需要在真机上验证，本机未编译运行。

### 仍未解决（如实声明）

- 未接入任何端侧模型，规则树仍是启发式原型；五张基准图来自同一组合成样本，不能作为准确率证据。
- 三段灰带（200/150/100）仍会被判为「红绿灯路口·注意」；更多亮度 / 尺度变体会拒判或误判，需要用独立数据验证。
- 真机编译、渲染、读屏、真实声音 / 振动与 TTS 朗读尚未验证（CoreSpeechKit TTS 不支持模拟器）；相机实时取帧、元服务卡片状态同步、手表协同仍未实现。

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
