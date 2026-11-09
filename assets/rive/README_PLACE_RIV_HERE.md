# 请把你的 .riv 文件放到这个目录

Trae 无法生成 `.riv`（Rive 二进制格式只能由 Rive 编辑器导出），本工程已把 Rive 的
「接入代码」全部写好，只差动画文件本身。

## 1. 需要你导出的文件（文件名必须一致）

| 序号 | 文件名 | 放置路径 | 建议状态机名 | 建议输入 | 触发时机 |
|---|---|---|---|---|---|
| 1 | `login_bot.riv` | `assets/rive/` | `LoginMachine` | `trigger: login_success` | 登录成功过渡 |
| 2 | `send_burst.riv` | `assets/rive/` | `SendMachine` | `trigger: send` | 点击发送消息 |
| 3 | `empty_state.riv` | `assets/rive/` | `EmptyMachine` | `boolean: isEmpty` | 会话列表为空 |

## 2. 导出要求

- 状态机名称、输入名称请使用**英文**，并与上表完全一致（区分大小写）。
- 第 1、2 个为一次性动画，用 **Trigger** 输入；第 3 个为循环插画，用 **Boolean** 输入。
- 画布建议：登录页 200×200、聊天页 96×96、列表空状态 240×240。
- 导出时勾选 `Export runtime format (.riv)`，不要导出 JSON。

## 3. 放入之后

```bash
flutter pub get      # 资源已在 pubspec 中声明，无需改 pubspec
flutter run -d windows   # 或 -d <android emulator id>
```

组件 `lib/widgets/rive_animation_slot.dart` 会自动检测文件是否存在：
- 存在 → 真实播放动画，并按状态机名/输入名驱动；
- 不存在 → 显示占位框（不崩溃、不阻塞 App）。

## 4. 如果你的动画名称与上表不同

只需修改 `lib/config/rive_assets.dart` 中的常量（路径、状态机名、输入名），
其它代码不用动。

## 5. 没有 .riv 时的降级表现

当前目录里只有本说明文件，所以 App 运行时会显示占位框（虚线边框 + 图标 + 提示文案），
其余功能（登录、私聊/群聊、搜索、未读、已读）完全可用，不影响课程演示。
