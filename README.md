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

| 图 | 场景 | 规则输出（合成图预设期望，设备未实测） |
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
- **测试**：新增 hypium 本地单测 68 项（`FeatureExtractor` 5、`SceneClassifier` 13、`ResultDedup` 7、`TaskGuard` 5、`DemoReport` 4、`FeedbackTracker` 15、`TtsServiceCore` 15、`VibrationCore` 4），加原模板 1 项；本机 API 24 工具链实测 **69/69 通过、0 失败**。其中 TTS 服务核心用假引擎 + 假时钟、震动核心用假平台端口做服务级测试，详见「第二轮复核修复」「第三轮复核修补」「队友验收修复」与「模拟器复测修复」。

### 任务状态与 Demo 对照（2026-12-29 第二批）

- **单飞任务守卫**：`TaskGuard` 让相册与 Demo 共用同一互斥状态（运行中按钮禁用，重置始终可用）；每次开始或取消都会推进令牌，异步回调只有令牌仍最新时才允许写 UI。
- **取消与重置**：重置立刻令在途任务失效；Demo 循环在每次关键 `await` 之后、任何 UI 回写之前校验令牌，取消后不再继续下一帧、不再更新结果卡，并停止语音与震动（已在执行中的一次异步操作会自然结束，但结果被丢弃）。启动新任务会清空上一任务的旧结果卡与演示报告。
- **资源清理**：Demo 每帧的 `PixelMap` / `ImageSource` 用 `finally` 释放；相册路径检查实际读取字节数，文件句柄、`ImageSource`、`PixelMap` 统一在 `finally` 中清理。
- **Demo 对照**：`DemoReport` 记录每条「期望 → 实测」与是否命中，结束语改为实际统计，不再固定宣称「共识别 5 类场景」。
- **错误可见**：打开相册失败、分析失败、Demo 失败通过独立的提示文本显示，不再依赖结果卡是否出现；首次操作失败也可见。
- **回调守卫**：语音状态只由 `TtsService` 的状态回调写入页面（页面不再直接写 `ttsStatus`）；`FeedbackTracker` 按 requestId 过滤旧请求回调。震动回调同时校验任务令牌与**帧令牌**（`feedbackFrameSeq`），旧帧回执不能覆盖新帧；`DistributedService` 把 start/stop 串行排队并用世代号在平台正常返回时尝试撤销被覆盖的旧 start，旧 stop 排在旧操作之后；平台拒绝或挂起时无法保证物理停止。

### 语音反馈通道（2026-12-29 第三批）

- **分层（便于服务级测试）**：`TtsServiceCore` 是纯 ArkTS 服务核心（假引擎/假时钟可测），`TtsService` 只做 CoreSpeechKit 适配与日志；`DistributedService` + `VibrationCore` 同理。
- **离线 TTS 接口接入（真机播放待验证）**：适配层使用 `@kit.CoreSpeechKit` 的 `textToSpeech.createEngine`（`online: 1` 离线模式），优先音色 `person: 13`（聆小珊），失败时回退 `person: 0`；`speak()` 提交离线合成与播报。`onComplete(type=0)` 只代表合成结束，`type=1` 才表示播报结束。
- **状态机驱动**：`FeedbackTracker` 把 `onStart → PLAYING`、`onComplete(type=1) → COMPLETED`、`onStop → STOPPED`；`onError` 在活跃状态 → `FAILED`，在 `STOPPING` 时 → `STOP_UNCONFIRMED`（错误不证明硬件已停止）；同请求的真实 `onStop` 是最终证据，可把 `FAILED` 收敛回 `STOPPED`。页面状态只来源于 `TtsService` 的 listener。Demo 结束只写进度摘要，不再覆盖语音状态。
- **逻辑通道与物理通道分离**：`engineRequestId` 单独记录最后一次真正提交成功、尚未终结的请求；逻辑上的新请求 B 尚未派发就被取消时，只要物理通道仍可能是旧请求 A，`stop()` 仍会调用 `engine.stop()`。`onError` 只作为逻辑错误证据，不清除物理通道；只有回调 id 与当前 `engineRequestId` 相同的 `onStop / type=1` 才能清除物理登记，旧请求 A 的迟到回调不会清掉已派发请求 B 的登记。停止成功以 `onStop / type=1` 为证据。
- **看门狗与停止语义**：`speak` 时武装终态看门狗；`onStart` 重新武装而非清除；`stop` 从停止动作开始单独计时停止看门狗；超时只进入 `UNCONFIRMED / STOP_UNCONFIRMED`（不宣布播完/失败），timer 带世代号防止旧回调影响新状态。`STOPPING` 期间收到 type=1 完成 → `COMPLETED`、onStop → `STOPPED`、onError → `STOP_UNCONFIRMED`；`UNCONFIRMED / STOP_UNCONFIRMED` 仍视为可能发声，`stop()` 会重试触达引擎。旧 requestId 回调不影响新请求；但旧物理请求的结束/停止回执可收敛当前停止中/未确认状态（旧语音自然结束收敛为 `STOPPED`，不会把已取消的未派发请求标为 `COMPLETED`）。
- **抢占与引擎复用**：新的 `speak()` 会使旧请求立即失效，并以 `queueMode: 1` 抢占播报（实时提示以最新为准）；并发请求共享同一次引擎创建，只有唯一创建者负责发布/释放引擎（页面销毁后到期的引擎只 shutdown 一次），销毁后不再尝试回退音色，`setListener` 抛错时释放刚创建的引擎。
- **生命周期**：页面 `aboutToAppear` 注册状态监听，`aboutToDisappear` 取消任务、复位忙碌标记、释放 TTS 引擎、停止震动；进入后台/页面隐藏不等于组件销毁，后台暂停规则尚未实现。
- **平台限制**：CoreSpeechKit 的 TTS 当前不支持模拟器，引擎创建失败会显示「语音播放失败」；API 24 编译与本地 Hypium 已通过，真机朗读、`onComplete` 回调时序与抢占行为仍需真机验证。

### 复核修复（2026-12-29 行简审计后）

- **Demo 资源路径**：`getRawFileContent` 改为传 `demo_sidewalk.png` 这类相对 `resources/rawfile` 的文件名（旧代码多拼了 `rawfile/` 前缀）。
- **提示语义**：见上文「规则提示文案」；README 标题、一句话、功能表、Demo 表、架构图同步去掉「端侧 AI」「低风险」「置信度」等误导表述。
- **语音状态单一事实来源**：删除页面里所有直接写 `ttsStatus` 的语句（识别中/未播报/冷却/演示结束/就绪等）；状态只由 `TtsService` 回调驱动。新任务开始与重置都会 `ttsService.stop()` 并在需要时清空旧结果卡。
- **震动**：新增帧令牌与任务令牌双重守卫；`DistributedService` 震动 start/stop 串行化 + 世代号，`stopVibrate` 改为 `async` 并捕获拒绝；新结果不请求震动或拒判时会停止旧震动。
- **TTS 取消/停止/生命周期**：见第三批说明（`STOPPING`、`STOP_UNCONFIRMED`、`UNCONFIRMED`、看门狗、setListener 失败释放、shutdown 分离 stop/shutdown）。
- **已知未做（保留声明）**：规则引擎仍是启发式、未接入模型；三段灰带仍判「红绿灯·命中注意规则」；`TaskGuard` 只丢弃迟到 UI 回写，未来真正异步/可取消的模型引擎需要自己的取消协议；相册整文件同步读取已设置 **20 MB** 上限（超出直接拒绝并提示），但仍是同步读取，大文件可能阻塞主线程；Demo 某帧读/解码抛错会中止整轮并停止旧语音/震动，但不会写入该帧 FAILED 统计；应用前后台暂停规则未实现。真机渲染、读屏、真实声音/振动/TTS 未验证。

### 第二轮复核修复（2026-12-29 行简第二轮，服务级模拟引擎测试）

- **看门狗**：`onStart` 仅重启终态看门狗、不再清除；`stop` 独立重启停止看门狗；timer 带 generation，旧 timer 不影响新请求。覆盖：onStart 后丢终态 → `UNCONFIRMED`；stop 后无 onStop → `STOP_UNCONFIRMED`。
- **未确认仍可停止**：新增 `mayBeActive()`；`stop()` 对 `UNCONFIRMED / STOP_UNCONFIRMED` 也回到 `STOPPING` 并重试触达 `engine.stop()`；停止抛错可再次重试。
- **物理/逻辑分离**：A 播放中发起 B、B 未派发即被取消时，仍调用 `engine.stop()`；旧物理请求 A 的 `onStop / type=1` 可收敛当前停止中状态，旧 requestId 不影响新请求。
- **终态语义**：`STOPPING` 收到 type=1 完成收敛为 `COMPLETED`；收到 onError 收敛为 `STOP_UNCONFIRMED`（错误不证明硬件已停，仍可重试）；`STOP_UNCONFIRMED / UNCONFIRMED` 的迟到合法回调可修正状态。

### 第三轮复核修补（2026-12-30，onError 与物理状态）

- **onError 不清除物理通道**：`onError` 只证明请求报错，不证明硬件已停止；`TtsServiceCore.handleError` 不再清空 `engineRequestId`。停止中异步 `onError` → `STOP_UNCONFIRMED`，再次 `stop()`/重置仍会触达 `engine.stop()`；同步 `engine.speak()` 抛错时也保留之前仍在播放的物理请求（`engineRequestId` 只在 speak 正常提交后更新）。
- **旧语音结束不冒认 B 完成**：A 播放中发起 B 且 B 未派发即被取消，随后 A 的 type=1 结束回调让当前逻辑状态收敛为 `STOPPED`（旧语音已结束 / 当前请求已取消），不再标记为 `COMPLETED`。
- **新增服务级测试**：`a_playing_b_async_error_keeps_physical_and_retry_reaches_engine`、`b_sync_speak_throw_keeps_old_physical_and_stop_reaches_engine`、`cancelled_b_not_completed_when_old_a_finishes`，并更新停止中异步 error 的断言为 `STOP_UNCONFIRMED` 后可重试成功。
- **范围**：这是行简第三轮报告的唯一窄范围修补；不再做第四轮全面审计，接下来进入队友协作评审与真机验收。

### 队友独立验收修复（2026-12-30 第四轮）

- **旧回调不再清除新物理登记**：`handleComplete` / `handleStop` 移除了“逻辑请求已失败就按旧物理回调清空 engineRequestId”的分支；只有 `requestId === engineRequestId` 的回调才清除物理登记。A 播放中 B 抢占并报错后，旧 A 的迟到 `onStop` / `type=1` 不会清掉 B 的登记，后续 `stop()` 仍会触达 `engine.stop()`。
- **Demo 识别失败即停旧语音**：`RecognitionPage.updateUIWithResult` 的非 OK 分支中，若 `ttsText` 为空（如 `FAILED`），调用 `ttsService.stop()`，避免第 4 张的语音在第 5 张失败后继续播报；非 OK 同时仍停止旧震动。
- **停止超时/报错可被真实停止回执恢复**：`FeedbackTracker.onStop` 允许同请求在 `FAILED` 状态下被真实 `onStop` 收敛为 `STOPPED`；停止看门狗超时 → `STOP_UNCONFIRMED` → 先收到错误 `FAILED` → 再收到真实 `onStop`，最终为 `STOPPED`。
- **补充/更新回归测试 4 项（新增 3、更新 1）**：新增 `old_a_complete_after_b_error_keeps_physical_and_stop_reaches_engine`、`stop_timeout_then_error_then_real_stop_recovers_stopped`、`real_stop_after_error_recovers_stopped`，并更新 `a_playing_b_async_error_keeps_physical_and_retry_reaches_engine`（迟到的旧 A onStop 不再清 B，B 的 onStop 才收敛）。Hypium 60 → 63。
- **引擎生命周期**：引擎创建改为唯一所有者（`factory.create(...).then` 内部发布/释放），并发等待者不再各自 shutdown；销毁后不再创建回退音色；`setListener` 失败 shutdown 一次并置 `FAILED`。
- **Demo 中止/切帧**：新帧开始隐藏上一帧结果卡并停止上一帧震动；Demo 失败 catch 中显式 `ttsService.stop()` 与 `stopVibrate()`。渐进 Demo 允许上一帧语音在新结果抢占前继续播放，新一轮结果会以 `queueMode=1` 抢占。
- **页面语义补充**：规则匹配分数显示为 0–100 分（非百分比）；结果卡内加入「静态图片规则实验 · 非安全评估 · 不得作为行动依据」；`string.json` 权限原因与卡片副标题去掉旧宣称。
- **平台限制（不变）**：CoreSpeechKit TTS 不支持模拟器；震动串行队列在平台拒绝或挂起时无法保证物理停止（挂起会阻塞队列），真机行为仍需验收。

### 队友复审修复（2026-12-30 第五轮）

- **收窄非 OK 分支的停播条件**：`RecognitionPage.updateUIWithResult` 由无条件 `else` 改为 `else if (failed)`。仅当识别失败（`FAILED`）且没有新语音文本时调用 `ttsService.stop()`；`INSUFFICIENT` 在 2 秒冷却期内的静默副本（`ttsText` 为空）不再打断第一条提示的朗读，冷却结束或事件变化产生新文本时仍正常播报。
- **验证**：API 24 清洁构建 `BUILD SUCCESSFUL`；Hypium **63/63** 通过（既有用例数不变）。队友提供的宿主模拟脚本 `page-check.cjs` 通过；`demo-cooldown.cjs` 冷却与失败对照从修复前的 **3/5**（1500 ms、1999 ms 两条重复拒判误停）提升到 **5/5**：失败帧仍停播、重复拒判 1500/1999 ms 保持原朗读、2000 ms 冷却结束后重新播报、重复 OK 帧保持原朗读。真机朗读、振动、读屏和 Demo 实测仍待验。

### 模拟器复测修复（2026-12-31 第六轮）

- **页面可滚动、页脚独立占位**：`RecognitionPage` 的内容区包进 `Scroll`（`Alignment.Top`、自动滚动条、弹簧边缘效果），页脚固定在滚动区外；状态标签改为可换行的 `Flex`，移除结果正文的 `maxLines(3)`。默认字号与系统“特大”字体下，五条 Demo 结果、免责声明、语音/振动状态均可通过滚动完整查看，重置按钮可用；`AppScope/app.json5` 增加 `configuration`，配置 `fontSizeScale: followSystem`、`fontSizeMaxScale: 2`。
- **边缘特征缩放归一化（修障碍物拒判）**：模拟器（Pura 90，HarmonyOS 6.1.1 API 24）实际把 256×256 样图按最近邻/盒式放大到 768×768，原位采样 `step=2` 的边缘密度会从双线性的 `ed=0.294` 跌到 `0.155`，落在 10% 裕度门控下被拒判。`FeatureExtractor` 改为先做 `block×block` 块平均得到约 256 边的规范亮度网格，再在网格上统计 `edgeDensity` / `horizontalEdgeRatio` / `botThirdEdgeDensity`；`SceneClassifier` 的障碍物三条分支阈值同步换算为规范化口径（`0.18/0.18`、`0.15`、`0.10`）。同一障碍物样图在最近邻、双线性、Lanczos 下 `ed≈0.227`，模拟器第 4 帧识别为「障碍物·命中警告规则·64 分」，Demo 由 4/5 恢复为 **5/5**（未改动任何样图、未按文件名设特例）。
- **无关界面截图拒判**：`SceneClassifier` 的人行道兜底规则（规则 7）补上 `edgeDensity > 0.08` 的纹理门槛；另加高亮+低暗部门控（`meanBrightness > 210 && darkRatio < 0.12` → 证据不足），覆盖边缘更密的界面截图或过曝画面。模拟器系统截屏得到的首页特征 `tB=202 mB=229 bB=250 ed=0.069 bv=59 dr=0.08 sp=48` 与结果页截图 `tB=202 mB=227 bB=242 ed=0.157 bv=64 dr=0.08 sp=40` 均返回「证据不足 / 未评估」；真实人行道+树照片（`ed=0.252`）仍为人行道。
- **真实楼梯照片回归**：核对模拟器相册 4 张真实照片时发现低纹理楼梯照 `bv=43` 被 `above(bv, 40)` 的 10% 裕度要求（实际需 ≥44）误拒；规则 4b 的方差阈值调整为 `38` 后，真实楼梯照与演示楼梯样图均稳定命中「楼梯·命中危险规则」。
- **振动权限与失败提示核对**：`module.json5` 已声明 `ohos.permission.VIBRATE`；模拟器 `sensorList.json` 无振动器，系统 `VibratorServiceClient` 返回 `ret:-1`，应用按设计显示「⚠️ 震动请求失败」，不是权限缺失。真机振动/朗读/读屏仍待验。
- **验证**：Hypium 63 → **69/69**（新增 `FeatureExtractor` 1 条、`SceneClassifier` 5 条：最近邻障碍物、稀疏/密集截图负例、真实人行道对照、真实楼梯对照）；`page-check.cjs` 与 `demo-cooldown.cjs` 5/5 继续通过。模拟器实测：标准字号 Demo 5/5（第 4 帧障碍物 ed=0.227、64 分命中）、大字体（系统“特大”）Demo 5/5 且五条报告/免责声明/反馈状态可滚动查看、重置可用；相册首页与结果页截图两类负例均拒判；4 张真实照片（人行道/障碍物/夜间红绿灯/楼梯）均命中。

### 结果卡特大字号复审（2026-12-31 第七轮）

蒋君泽在 Pura 90 Pro 模拟器上发现，特大字号下第一张「未命中高风险规则」末尾被裁掉，第五张「命中危险规则」越出卡片。卢镇霆在 Pura 90 上复现并应用蒋君泽提供的两行补丁，将场景和规则提示的容器改为可换行的 `Flex`，保留系统字号。

- Pura 90 模拟器（API 24，1320×2856）上，卡片内容右界为 1135 px。特大字号下，两条提示的右界分别从 1446、1264 px 收回到 916、734 px。标准字号下保持同行。两种字号的 Demo 均命中 5/5，滚动后可见五条报告和反馈状态，重置后结果清空。
- 布局回归独立于 Hypium。每种字号各跑一次 Demo，在第一张和第五张结果出现时分别执行 `hdc shell uitest dumpLayout`，用 `hdc file recv` 把输出路径对应的文件保存为 `first.json` 和 `fifth.json`。在仓库根目录运行 `node tests/check-result-layout.cjs first.json fifth.json`，检查场景与规则提示的原始横向边界是否在容器内。

### 仍未解决（如实声明）

- 未接入任何端侧模型，规则树仍是启发式原型；五张基准图来自同一组合成样本，不能作为准确率证据。
- 三段灰带（200/150/100）仍会被判为「红绿灯路口·命中注意规则」；更多亮度 / 尺度变体会拒判或误判，需要用独立数据验证。
- DevEco API 24 编译、Hypium 本地单测与 HarmonyOS 6.1.1 API 24 手机模拟器（Pura 90）Demo/相册/布局/大字体已实测；真机渲染、读屏、真实声音/振动与 TTS 朗读尚未验证（CoreSpeechKit TTS 不支持模拟器，模拟器无振动器）。相机实时取帧、元服务卡片状态同步、手表协同仍未实现。

---

## ✅ 构建与测试证据（本机，API 24）

- 工具链：DevEco Studio 自带 Node / Hvigor / JBR + HarmonyOS 6.1.1 Release SDK 6.1.1.125（API 24）。
- 构建：`hvigorw clean assembleHap --mode module -p product=default -p module=entry@default --no-daemon` → **BUILD SUCCESSFUL**（生成未签名 HAP；未安装到设备）。
- 单测：`hvigorw test --mode module -p module=entry@default --no-daemon` → **Tests run: 69, Failure: 0, Error: 0, Pass: 69, Ignore: 0**（含新增 68 项与模板 1 项）。
- 服务级测试：`TtsService.test.ets` 用 `FakeEngine` + `FakeScheduler` 注入 `TtsServiceCore`，覆盖 onStart 丢终态、stop 无回执、未确认重试、A/B 物理逻辑分离、共享 pending create 销毁只 shutdown 一次、setListener 失败释放、停止中终态、onError 保留物理通道可重试、旧回调不清新物理登记、停止超时+错误+真实停止恢复、旧语音结束不冒认 B 完成、旧 timer/id 隔离等 15 条；`VibrationCore.test.ets` 用假端口覆盖正常、拒绝、延迟撤销等 4 条。
- 单测运行在宿主环境。`RecognitionPage` 的模拟器验证见第六、七轮记录，真机硬件行为仍需设备验收。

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
