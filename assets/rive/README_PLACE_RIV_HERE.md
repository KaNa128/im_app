# Rive 动画文件说明

本目录存放 App 使用的 `.riv` 运行时文件。**当前两个文件均已就位并接入**，无需再改代码。

## 1. 文件清单

| 文件名 | 状态机名 | 输入 | 播放位置 | 状态 |
|---|---|---|---|---|
| `send_burst.riv` | `SendStateMachine` | `trigger: send`（ViewModel 触发器） | 点击发送 → 全屏遮罩层播放一次 | 已就位 |
| `empty_state.riv` | `EmptyStateMachine` | `boolean: isEmpty` | 会话列表为空时循环播放 | 已就位 |

> `send_burst.riv` 使用新版 Data Binding 导出：状态机本身没有 SM 输入，
> 触发器 `send` 位于 `ViewModel1` 中。`rive_animation_slot.dart` 会先尝试
> SM 输入，失败后自动 `AutoBind` ViewModel 并触发其中的 `send`。

## 2. 两处的接入方式

### send_burst.riv（发送动画）

- 触发：聊天页点击发送按钮
- 方式：`lib/widgets/send_flight_overlay.dart` 通过 `OverlayEntry` 插入**全屏遮罩**
  - 覆盖范围包含顶部标题栏（Windows 实测已盖住 AppBar）
  - `AbsorbPointer` 拦截点击，动画期间不会误触下方控件
  - 深色底 `#262626` 铺满，`RiveWidget` 用 `BoxFit.contain` 居中
  - 时长 450ms，结束后 220ms 淡出并移除
- 素材建议：画板比例接近 16:10，纸飞机从右下角飞向左上角并飞出画板边界

### empty_state.riv（空状态插画）

- 触发：会话列表没有任何会话
- 方式：`lib/pages/chat_list_page.dart` 空分支内 `RiveAnimationSlot`（200×200），
  `initialBooleans: {'isEmpty': true}` 后由 Rive 内部循环
- 演示入口：个人页 →「清空会话列表（调试）」，只隐藏列表项，聊天记录与群聊保留

## 3. 替换 / 更新动画的流程

1. 在 Rive 编辑器导出 Runtime 格式（`.riv`，不要 JSON）
2. 覆盖本目录中的同名文件
3. 直接 `flutter run`（资源已在 `pubspec.yaml` 声明，无需改配置）

若状态机名或触发器名与上表不同，只需改 `lib/config/rive_assets.dart` 的常量：

```dart
static const String sendBurst = 'assets/rive/send_burst.riv';
static const String sendMachine = 'SendStateMachine';
static const String sendTrigger = 'send';
static const String emptyState = 'assets/rive/empty_state.riv';
static const String emptyMachine = 'EmptyStateMachine';
static const String emptyIsEmpty = 'isEmpty';
```

## 4. 导出时必须注意

| 项 | 要求 |
|---|---|
| 画板背景 | `send_burst.riv` 需**接近遮罩底色**或保持不透明深色（Android 端 `rive_native` 输出的画板纹理不带 alpha，透明画板会变成深灰方块） |
| 内容占比 | 动画元素要铺满画板，否则全屏后只占中间一小块 |
| 状态机名 | 区分大小写，与上表一致 |
| ViewModel | 导出时勾选 ViewModel 实例，否则绑定失败会回退为占位框 |
| 水印 | 免费版会在角落出现 `NuRiveWordmark` 水印 |

## 5. 文件缺失时的降级表现

`.riv` 不存在或解码失败时，`RiveAnimationSlot` 显示虚线占位框（带错误原因），
**不崩溃、不阻塞页面**，登录/列表/聊天/搜索等全部功能照常可用。
