# 👁️ 「听·见」— 静态图片规则提示原型（实验性）

> 不含端侧 AI 模型；输出不是安全评估，不得作为行动依据，也不代表可以安全通行
> 2026 中国高校计算机大赛 · 人工智能创意赛（鸿蒙赛道）· 应用创新赛道

---

## 🎯 一句话

「听·见」是鸿蒙端的离线静态图片规则提示实验：用像素统计特征尝试区分人行道、红绿灯路口、楼梯、障碍物、车辆 5 类场景，给出规则匹配结果、离线语音与震动。不含端侧 AI 模型；输出不是安全评估，不得作为行动依据。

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
  + 场景 + 规则提示等级(含未评估) + 原因 + 引擎标识
    ┌───────┼───────┐
 🔊 离线TTS  📳 震动  ⌚ 手表协同📋
```

---

## ✨ 核心功能

| 功能 | 说明 |
|------|------|
| 🔍 **5 类场景识别** | 人行道 · 红绿灯路口 · 楼梯 · 障碍物 · 车辆 |
| ⚠️ **规则提示（非安全评估）** | 未命中高风险规则 → 命中注意规则 → 命中警告规则 → 命中危险规则；证据不足时显示「未评估」 |
| 🛡️ **证据不足拒判** | 纯色/近似纯色，或所有规则分支都缺乏阈值裕度时输出「证据不足」，不猜场景、不请求震动 |
| 🔊 **离线 TTS（接口已接入）** | CoreSpeechKit 离线文本转语音朗读提示文案；状态：未启用 / 已请求 / 播放中 / 停止中 / 已播完 / 已停止 / 停止未确认 / 状态未确认 / 失败。真机朗读尚未验证 |
| 📳 **震动反馈** | 命中警告 / 危险规则时请求手机震动（手表协同未实现） |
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

| 图 | 场景 | 规则输出（非风险评估） |
|----|------|---------|
| demo_sidewalk.png | 🟢 人行道 | 未命中高风险规则 |
| demo_trafficlight.png | 🟡 红绿灯路口 | 命中注意规则 |
| demo_stairs.png | 🔴 楼梯 | 命中危险规则 |
| demo_obstacle.png | 🟠 障碍物 | 命中警告规则 |
| demo_vehicle.png | 🔴 车辆 | 命中危险规则 |

无需相机、相册、网络，适合竞赛现场演示。

每次识别结果都会与期望场景逐项比对，结束时显示「处理张数 / 命中张数 / 实测类别数」；拒判和失败不算命中，也不计入识别出的类别。

Demo 是固定合成图的流程演示，不代表真实环境识别能力；`getRawFileContent` 传入的文件名相对于 `resources/rawfile` 根目录。

---

## 🛡️ 不确定性与安全边界（2026-12-29 升级）

- **结果状态**：`DetectionResult.status` 区分 `ok` / `insufficient`（证据不足）/ `failed`（读取或引擎失败）；`reason` 记录原因，`source` 记录引擎标识。
- **未评估**：`DangerLevel.UNKNOWN = -1`，未知场景默认映射为未评估而不是安全；非 `ok` 结果不展示匹配分数、不请求震动。
- **不承诺通行**：提示文案改为「图片中可能包含…，规则匹配结果为…。这是静态图片提示，不代表通行建议」，不再出现「可以安全通行 / 请谨慎通过 / 请小心绕行 / 请立即停止」。
- **失败与识别分离**：读像素异常或尺寸非法时 `RuleEngine` 抛出，`RuleSceneEngine` 转为 `failed` 结果；全零特征不再进入分类器。
- **低信息门控**：亮度标准差 < 1 且边缘密度 < 0.001 的纯色 / 近似纯色画面直接拒判（不覆盖所有过暗 / 过曝场景）。
- **阈值裕度门控**：每个阈值判断要求至少 10% 的相对裕度；某条分支条件贴边就不算命中，可能落入后续规则或最终拒判。红绿灯样图 RGB×0.8 由旧的「人行道·安全·79%」改为「证据不足」；×1.2 由旧的「楼梯·危险·56%」改为「红绿灯路口·命中注意规则·66%」。代价是部分贴边输入（如车辆样图 ×1.2）也会拒判，这是有意的保守取舍。
- **去重修复**：去重从 `SceneClassifier` 拆到 `ResultDedup`；同一事件（状态 + 场景 + 规则等级）在 2000 ms 冷却期内只提示一次，后续帧返回静默副本；场景变化或规则等级升高立即提示。
- **规则提示文案**：`DangerLabels` 不再输出「低风险/注意/警告/危险」这类世界风险结论，改为「未命中高风险规则 / 命中注意规则 / 命中警告规则 / 命中危险规则 / 未评估」；界面「置信度」改为「规则匹配分数」，明确它只是启发式分支公式的得分，不是校准概率；页面标签为「规则提示」。
- **反馈状态**：`TtsService` 接入 CoreSpeechKit 离线 TTS，`FeedbackTracker` 区分 未启用 / 已请求 / 播放中 / 停止中 / 已完成 / 已停止 / 停止未确认 / 状态未确认 / 失败；`DistributedService.vibrate` 返回是否成功发起请求，stopVibrate 异步等待并捕获失败。状态栏不再用 600 ms 定时器伪造「已震动」。
- **测试**：新增 hypium 本地单测 39 项（`FeatureExtractor` 4、`SceneClassifier` 8、`ResultDedup` 7、`TaskGuard` 5、`DemoReport` 4、`FeedbackTracker` 11），加原模板 1 项；本机 API 24 工具链实测 **40/40 通过、0 失败**。

### 任务状态与 Demo 对照（2026-12-29 第二批）

- **单飞任务守卫**：`TaskGuard` 让相册与 Demo 共用同一互斥状态（运行中按钮禁用，重置始终可用）；每次开始或取消都会推进令牌，异步回调只有令牌仍最新时才允许写 UI。
- **取消与重置**：重置立刻令在途任务失效；Demo 循环在每次关键 `await` 之后、任何 UI 回写之前校验令牌，取消后不再继续下一帧、不再更新结果卡，并停止语音与震动（已在执行中的一次异步操作会自然结束，但结果被丢弃）。启动新任务会清空上一任务的旧结果卡与演示报告。
- **资源清理**：Demo 每帧的 `PixelMap` / `ImageSource` 用 `finally` 释放；相册路径检查实际读取字节数，文件句柄、`ImageSource`、`PixelMap` 统一在 `finally` 中清理。
- **Demo 对照**：`DemoReport` 记录每条「期望 → 实测」与是否命中，结束语改为实际统计，不再固定宣称「共识别 5 类场景」。
- **错误可见**：打开相册失败、分析失败、Demo 失败通过独立的提示文本显示，不再依赖结果卡是否出现；首次操作失败也可见。
- **回调守卫**：语音状态只由 `TtsService` 的状态回调写入页面（页面不再直接写 `ttsStatus`）；`FeedbackTracker` 按 requestId 过滤旧请求回调。震动回调同时校验任务令牌与**帧令牌**（`feedbackFrameSeq`），旧帧回执不能覆盖新帧；`DistributedService` 用串行队列 + 世代号保证被覆盖的旧 start 会被撤销、旧 stop 不影响其后的新震动。

### 语音反馈通道（2026-12-29 第三批）

- **离线 TTS 接口接入（真机播放待验证）**：`TtsService` 使用 `@kit.CoreSpeechKit` 的 `textToSpeech.createEngine`（`online: 1` 离线模式），优先音色 `person: 13`（聆小珊），失败时回退 `person: 0`；`speak()` 提交离线合成与播报。`onComplete(type=0)` 只代表合成结束，`type=1` 才表示播报结束。
- **状态机驱动**：`FeedbackTracker` 把 `onStart → PLAYING`、`onComplete(type=1) → COMPLETED`、`onStop → STOPPED`、`onError → FAILED` 映射为显式状态；页面状态只来源于 `TtsService` 的 listener。Demo 结束只写进度摘要，不再覆盖语音状态。
- **取消与停止区分**：`cancel()` 先进入 `STOPPING`（取消请求已生效，不等同硬件已停）；请求尚未提交给引擎时直接 `confirmStopped()`；已提交则调用 `engine.stop()` 并等待 `onStop` 回执进入 `STOPPED`；`stop()` 抛错进入 `STOP_UNCONFIRMED`。15 s 看门狗在缺少终态回调时显示 `UNCONFIRMED / STOP_UNCONFIRMED`（不宣布播完/失败），后续迟到的合法回调仍可修正状态。旧 requestId 的回调一律忽略。
- **抢占与引擎复用**：新的 `speak()` 会使旧请求立即失效，并以 `queueMode: 1` 抢占播报（实时提示以最新为准）；并发请求共享同一次引擎创建（`engineTask`），`setListener` 抛错时释放刚创建的引擎，页面销毁后到期的引擎会被主动释放、listener 解绑。
- **生命周期**：页面 `aboutToAppear` 注册状态监听，`aboutToDisappear` 取消任务、复位忙碌标记、释放 TTS 引擎、停止震动；进入后台/页面隐藏不等于组件销毁，后台暂停规则尚未实现。
- **平台限制**：CoreSpeechKit 的 TTS 当前不支持模拟器，引擎创建失败会显示「语音播放失败」；API 24 编译与本地 Hypium 已通过，真机朗读、`onComplete` 回调时序与抢占行为仍需真机验证。

### 复核修复（2026-12-29 行简审计后）

- **Demo 资源路径**：`getRawFileContent` 改为传 `demo_sidewalk.png` 这类相对 `resources/rawfile` 的文件名（旧代码多拼了 `rawfile/` 前缀）。
- **提示语义**：见上文「规则提示文案」；README 标题、一句话、功能表、Demo 表、架构图同步去掉「端侧 AI」「低风险」「置信度」等误导表述。
- **语音状态单一事实来源**：删除页面里所有直接写 `ttsStatus` 的语句（识别中/未播报/冷却/演示结束/就绪等）；状态只由 `TtsService` 回调驱动。新任务开始与重置都会 `ttsService.stop()` 并在需要时清空旧结果卡。
- **震动**：新增帧令牌与任务令牌双重守卫；`DistributedService` 震动 start/stop 串行化 + 世代号，`stopVibrate` 改为 `async` 并捕获拒绝；新结果不请求震动或拒判时会停止旧震动。
- **TTS 取消/停止/生命周期**：见第三批说明（`STOPPING`、`STOP_UNCONFIRMED`、`UNCONFIRMED`、看门狗、setListener 失败释放、shutdown 分离 stop/shutdown）。
- **已知未做（保留声明）**：规则引擎仍是启发式、未接入模型；三段灰带仍判「红绿灯·命中注意规则」；`TaskGuard` 只丢弃迟到 UI 回写，未来真正异步/可取消的模型引擎需要自己的取消协议；相册同步读取整文件没有大小上限；Demo 某帧读/解码抛错会走外层 catch 中止且不计入该帧报告；应用前后台暂停规则未实现。真机渲染、读屏、真实声音/振动/TTS 未验证。

### 仍未解决（如实声明）

- 未接入任何端侧模型，规则树仍是启发式原型；五张基准图来自同一组合成样本，不能作为准确率证据。
- 三段灰带（200/150/100）仍会被判为「红绿灯路口·命中注意规则」；更多亮度 / 尺度变体会拒判或误判，需要用独立数据验证。
- DevEco API 24 编译与 Hypium 本地单测已通过；真机渲染、读屏、真实声音 / 振动与 TTS 朗读尚未验证（CoreSpeechKit TTS 不支持模拟器）。相机实时取帧、元服务卡片状态同步、手表协同仍未实现。

---

## ✅ 构建与测试证据（本机，API 24）

- 工具链：DevEco Studio 自带 Node / Hvigor / JBR + HarmonyOS 6.1.1 Release SDK 6.1.1.125（API 24）。
- 构建：`hvigorw clean assembleHap --mode module -p product=default -p module=entry@default --no-daemon` → **BUILD SUCCESSFUL**（生成未签名 HAP；未安装到设备）。
- 单测：`hvigorw test --mode module -p module=entry@default --no-daemon` → **Tests run: 40, Failure: 0, Error: 0, Pass: 40, Ignore: 0**（含新增 39 项与模板 1 项）。
- 说明：以上为本机工具链实测；测试运行在宿主环境，不覆盖 `RecognitionPage` / `TtsService` / `RuleEngine` / `DistributedService` 的设备行为。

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
