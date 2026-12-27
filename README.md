# 雪下得那么认真（im_app）

课程期末考查项目：Flutter 实现的类微信即时通信 App，覆盖 **Windows 桌面 + Android** 双端。

实时通信走 `web_socket_channel`，查询走 HTTP；正式部署时数据由服务端 MySQL 承载，当前演示版由内置 Mock 后端在内存中模拟（客户端**不直连数据库、不建本地表**）。
默认启用内置 Mock 后端（`USE_MOCK=true`），无任何外部服务也能完整演示。

## 快速启动

```powershell
# Windows
flutter pub get
flutter run -d windows

# Android（需先启动模拟器）
$env:FLUTTER_STORAGE_BASE_URL=""   # 必须清空，否则找不到引擎包
flutter run -d emulator-5554
```

登录账号：`demo` / `123456`（任意用户名 + `123456` 均可）。

## 切换真实后端

```powershell
flutter run -d windows ^
  --dart-define=USE_MOCK=false ^
  --dart-define=API_BASE_URL=http://localhost:8080 ^
  --dart-define=WS_URL=ws://localhost:8080/ws
```

Android 模拟器访问宿主机请用 `10.0.2.2`。

## 功能一览

| 模块 | 说明 |
|---|---|
| 登录页 | 表单校验、密码显隐、登录中状态、错误提示 |
| 会话列表 | 置顶排序、未读角标、在线状态、下拉刷新、时间格式化、空状态 Rive |
| 搜索 | 300ms 防抖、服务端全局搜索、关键词高亮、点击跳转 |
| 聊天页 | 私聊/群聊复用、历史分页、时间分隔、乐观发送、ack 回填、失败重发 |
| 新建群聊 | 填群名 + 多选好友 → 创建 → 自动进群 |
| Rive 动画 | 发送时全屏遮罩播放纸飞机；列表空状态循环插画 |
| 个人页 | 资料卡、功能入口、退出登录、Mock 调试入口 |

## 技术栈

Flutter 3.47.2 / Dart 3.13.2 · flutter_riverpod 3.5.0 · web_socket_channel 3.0.3 ·
http 1.6.0 · rive 0.14.11 · intl 0.20.3

## 目录结构

```
lib/
├─ config/     # 地址、超时、接口路径、Rive 常量
├─ models/     # User / Conversation / Message / SearchHit / WsEvent
├─ services/   # HTTP、WS、仓库层 + mock/（MockServer / MockChatApi / MockWsClient）
├─ state/      # Riverpod 控制器与聊天会话状态
├─ pages/      # 登录、会话列表、聊天、个人页、新建群聊、新建会话弹层、Rive 预览
├─ widgets/    # 气泡、会话项、输入栏、搜索、空状态、连接条、Rive 槽位、发送覆盖层
├─ theme/      # 类微信配色与主题
└─ utils/      # 时间格式化
assets/rive/   # .riv 动画 + 使用说明
```

## 文档

| 文档 | 内容 |
|---|---|
| [.trae/documents/项目说明与四人分工.md](.trae/documents/项目说明与四人分工.md) | 双端启动、功能实现、**各功能演示方法**、需求对比、四人分工 |
| [.trae/documents/plan.md](.trae/documents/plan.md) | 技术选型、分层架构、接口契约（HTTP + WS）、风险清单 |
| [assets/rive/README_PLACE_RIV_HERE.md](assets/rive/README_PLACE_RIV_HERE.md) | Rive 文件清单、状态机名、替换流程与导出要求 |
