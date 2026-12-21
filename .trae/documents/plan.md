# 类微信即时通信 App — 设计方案（plan.md）

> 状态：**已确认并实施完成**（第 6 节 8 个步骤全部落地，双端运行验证通过）
> 项目根目录：`e:\Flutter code\work`
> 目标：课程期末考查。Flutter 客户端 + WebSocket 实时通信 + 服务端 MySQL 持久化。
> 编制日期：2026-11-09；最近同步：2026-12-21（补录新建群聊、全屏 Rive 覆盖层、清空语义）

---

## 0.1 已确认的决策（2026-11-09 用户确认）

| 事项 | 确认结果 | 对方案的影响 |
|---|---|---|
| 后端服务 | 没有可用后端；即使有也可关闭，**优先保证本项目可运行** | 增加"离线演示数据"模式（Mock 后端，走同一套接口契约），默认 `USE_MOCK=true`，无服务端也能完整演示 UI 与收发流程 |
| 运行平台 | **Windows 桌面 + Android 模拟器** | `flutter create --platforms=windows,android`；地址默认 Android `10.0.2.2`、Windows `localhost` |
| MySQL | 现有库**没有本项目任何表** | 客户端只按第 4 节契约实现，不假设任何表结构；服务端建表时按 4.4 字段清单对齐 |
| Rive / 依赖 | **优先最新版本**，可自动升级 | `rive ^0.14.11`（最新稳定版，新 API）；其余依赖取 pub 最新稳定版 |

> 默认沿用：不实现本地缓存、搜索为全局搜索。若后续需要调整，另行确认。

---

## 0. 现状与环境核查结论

| 项目 | 结论 |
|---|---|
| 工作目录 | `e:\Flutter code\work` 当前为**空目录**，需从零初始化 Flutter 工程 |
| Flutter | 3.47.2 stable / Dart 3.13.2，可直接使用 |
| pub.dev 连通性 | 已验证 `https://pub.dev/api/packages/rive` 返回 200，`flutter pub get` 预计可正常拉包 |
| github.com 连通性 | **不可达**（`flutter --version` 时 `fetch --tags` 超时）。仅影响 `flutter upgrade` 与部分 GitHub raw 资源，不影响 pub 依赖解析 |
| rive 最新稳定版 | **0.14.11**（依赖 `rive_native 0.1.11`）。注意：该版本已**移除**旧的 `RiveAnimation` / `StateMachineController`，改用 `RiveWidgetController` + `StateMachineSelector` + `StateMachine` 输入（详见第 5 节） |
| .riv 文件 | Trae **无法生成**（Rive 为编辑器产出的二进制格式），本方案只做"预留 + 占位 + 零代码接入" |

---

## 1. 技术选型与理由

### 1.1 选型表

| 层次 | 选型 | 版本 | 选择理由 |
|---|---|---|---|
| 框架 | Flutter stable | 3.47.2（Dart 3.13.2） | 环境已安装；单代码库覆盖 Android / Windows / Web，便于答辩演示 |
| 实时通信 | `web_socket_channel` | `^3.0.3` | Flutter 官方维护的 WebSocket 封装，跨平台（IO/Web 通用），无需自写协议层 |
| HTTP | `http` | `^1.6.0` | Dart 官方维护、API 简单、体积小；本项目接口量小，不需要 dio 的拦截器生态 |
| 状态管理 | `flutter_riverpod` | `^3.5.0` | 依赖注入 + `StreamProvider` 天然适配 WebSocket 事件流；`AsyncValue` 直接表达"加载中/成功/失败"，分页与搜索状态清晰；无需代码生成（不引入 build_runner） |
| Rive 运行时 | `rive` | `^0.14.11` | 官方运行时，支持 Android/iOS/Windows/Web；`RiveWidgetController` 可指定状态机并按名触发输入 |
| 时间格式化 | `intl` | `^0.20.3` | 消息时间分组（今天/昨天/日期）、`HH:mm` 格式化 |
| 代码规范 | `flutter_lints` | Flutter 模板自带版本 | 静态检查，答辩时 `flutter analyze` 零告警 |
| 本地数据库 | **不引入** | — | 按需求：聊天记录以服务端 MySQL 为准，客户端不建 `messages` 表 |
| 网络库 dio | **不引入** | — | 避免重复能力，减少依赖与解释成本 |
| JSON 序列化 | 手写 `fromJson/toJson` | — | 模型约 6 个，手写即可，避免 codegen 复杂度 |

### 1.2 明确约束：客户端**不直连 MySQL**

```
┌──────────────┐   WebSocket (实时)   ┌──────────────┐   JDBC/SQL    ┌────────┐
│ Flutter 客户端 │ ───────────────────▶ │  后端服务     │ ────────────▶ │ MySQL  │
│              │   HTTP (查询/登录)    │ (WS + REST)   │               │        │
└──────────────┘ ───────────────────▶ └──────────────┘               └────────┘
```

理由（写入方案，答辩可直接引用）：

1. **安全**：MySQL 凭据若下发到客户端，反编译即可拿到数据库账号；移动端/浏览器也不允许裸 TCP 访问 3306。
2. **架构正确性**：MySQL 不跨公网暴露，只有服务端能访问；客户端只认"消息协议"。
3. **跨端一致性**：Flutter Web / Android 都没有官方 MySQL 客户端；而 HTTP/WS 全平台一致。
4. **课程要求**：题目明确"后端 WebSocket + MySQL，Flutter 客户端不得直连 MySQL"。

因此：**客户端所有读写 = WebSocket 消息 或 HTTP 接口**，无第三种路径。

### 1.3 分层架构

```
UI 层（pages / widgets）
        ↓ 只依赖状态与模型
状态层（state/*.dart，Riverpod Notifier / AsyncNotifier）
        ↓
数据聚合层（services/chat_repository.dart：HTTP 拉取 + WS 推送合并、乐观更新、去重）
        ↓
协议层（services/ws_client.dart：鉴权/心跳/重连/事件流）
        （services/chat_api.dart、auth_service.dart：HTTP 请求）
        ↓
传输层（web_socket_channel / http）
```

---

## 2. 项目目录结构（计划生成的完整文件树）

```
e:\Flutter code\work\
├─ .trae/
│  └─ documents/
│     └─ plan.md                         # 本文档
├─ pubspec.yaml                          # 依赖 + assets/rive 声明
├─ assets/
│  └─ rive/
│     ├─ README_PLACE_RIV_HERE.md        # 占位说明（用户放入 .riv 的唯一入口）
│     ├─ send_burst.riv                  # ← 用户提供（当前不存在）
│     └─ empty_state.riv                 # ← 用户提供（当前不存在）
├─ lib/
│  ├─ main.dart                          # 启动、RiveNative.init、ProviderScope
│  ├─ app.dart                           # MaterialApp、主题、路由表
│  ├─ config/
│  │  ├─ app_config.dart                 # HTTP baseUrl / WS url / 超时 / 分页大小
│  │  ├─ api_endpoints.dart              # 所有 HTTP 路径常量
│  │  └─ rive_assets.dart                # 2 个 .riv 路径 + 状态机名 + 输入名常量
│  ├─ models/
│  │  ├─ user.dart                       # User / Group
│  │  ├─ conversation.dart               # Conversation + 未读/最后消息
│  │  ├─ message.dart                    # Message + MessageStatus 枚举
│  │  ├─ search_hit.dart                 # 搜索结果条目
│  │  └─ ws_event.dart                   # WS 信封 + 事件类型常量
│  ├─ services/
│  │  ├─ http_client.dart                # http 封装：baseUrl、token 头、超时、错误归一
│  │  ├─ auth_service.dart               # 登录/当前用户/退出
│  │  ├─ chat_api.dart                   # 会话列表/历史分页/搜索/好友/群
│  │  ├─ ws_client.dart                  # WebSocket 连接、鉴权、心跳、重连、事件流
│  │  └─ chat_repository.dart            # HTTP+WS 聚合、乐观发送、ack、已读、未读
│  ├─ state/
│  │  ├─ auth_controller.dart            # 登录状态（未登录/登录中/已登录/失败）
│  │  ├─ connection_controller.dart      # WS 连接状态（供顶部横幅展示）
│  │  ├─ conversation_controller.dart    # 会话列表 + 搜索
│  │  ├─ chat_controller.dart            # 单个会话的消息、分页、发送
│  │  └─ providers.dart                  # 所有 Provider 汇总
│  ├─ pages/
│  │  ├─ login_page.dart                 # LoginPage
│  │  ├─ chat_list_page.dart             # ChatListPage（会话=好友+群聊）
│  │  ├─ chat_page.dart                  # ChatPage（私聊/群聊复用）
│  │  ├─ profile_page.dart               # ProfilePage
│  │  ├─ create_group_page.dart          # 新建群聊（填群名 + 多选好友）
│  │  ├─ rive_preview_page.dart          # Rive 动画预览页
│  │  └─ new_chat_sheet.dart             # 好友/群列表选择器（底部弹层）
│  ├─ widgets/
│  │  ├─ message_bubble.dart             # MessageBubble
│  │  ├─ rive_animation_slot.dart        # RiveAnimationSlot（核心预留组件）
│  │  ├─ send_flight_overlay.dart        # 发送动画全屏遮罩层（OverlayEntry）
│  │  ├─ conversation_tile.dart          # 会话行（头像/标题/最后消息/未读/时间）
│  │  ├─ message_composer.dart           # 输入栏 + 发送按钮（含 Rive 槽位）
│  │  ├─ search_field.dart               # 顶部搜索框（防抖）
│  │  ├─ search_result_panel.dart        # 搜索结果列表 + 关键词高亮
│  │  ├─ empty_state.dart                # 空状态容器（可嵌入 Rive 槽位）
│  │  └─ connection_banner.dart          # 连接中/已断开提示条
│  ├─ theme/
│  │  └─ app_theme.dart                  # 类微信配色、圆角、字号、气泡色
│  └─ utils/
│     └─ time_format.dart                # 会话时间/消息时间分组
└─ (android/ windows/ web/ 等平台目录由 flutter create 生成)
```

> 说明：不额外生成 `test/`，除非进入实现阶段后需要验证解析逻辑（可选）。

---

## 3. 页面与组件清单（每个文件职责）

| 文件 | 类型 | 职责 | 关键实现点 |
|---|---|---|---|
| `lib/main.dart` | 入口 | 初始化绑定、`RiveNative.init()`（try/catch 容错）、`ProviderScope`、`runApp` | Rive 初始化失败不能阻塞启动 |
| `lib/app.dart` | 根组件 | `MaterialApp`、主题、路由（login / chatList / chat / profile） | 未登录跳登录页；已登录进会话列表 |
| `lib/pages/login_page.dart` | 页面 | 用户名/密码输入、表单校验、登录按钮 loading、错误提示 | 登录成功 → 直接跳转会话列表（不接 Rive 动画） |
| `lib/pages/chat_list_page.dart` | 页面 | 会话列表（私聊 + 群聊混合）、未读角标、置顶排序、顶部搜索框、下拉刷新、**空状态 Rive** | 搜索 300ms 防抖；点击会话进入 ChatPage；右下角"发起聊天"打开 `new_chat_sheet` |
| `lib/pages/chat_page.dart` | 页面 | **私聊/群聊复用**：历史消息倒序列表、上拉加载更早消息、时间分隔、发送栏、已读上报、**发送 Rive 微交互** | 私聊不显示发送者名字；群聊显示昵称+头像；断线时发送按钮禁用并提示 |
| `lib/pages/profile_page.dart` | 页面 | 当前用户信息、好友/群聊入口、关于、退出登录 | 退出后清理 WS 连接与状态 |
| `lib/pages/new_chat_sheet.dart` | 组件 | 好友列表 + 群列表（HTTP 获取），点击建立/进入会话 | 复用 `conversation_tile`；私聊若不存在则调用建会话接口 |
| `lib/widgets/message_bubble.dart` | 组件 | 气泡布局：我方绿色右侧 / 对方白色左侧、群聊头像与昵称、时间、状态图标（sending/sent/failed）、失败可点重发 | 文本自动换行、最大宽度 72%、圆角 16、无阴影或极轻阴影 |
| `lib/widgets/rive_animation_slot.dart` | 组件 | **Rive 统一接入点**：加载 `.riv`、指定状态机、按名驱动输入；文件缺失/解码失败 → 占位框，不崩溃 | 对外字段见 5.2；`onInit` 回传可操作句柄 |
| `lib/widgets/conversation_tile.dart` | 组件 | 头像、标题（私聊=对方昵称，群聊=群名）、最后一条消息摘要、时间、未读数 | 群聊头像用叠图或图标区分（无图片资源时用首字圆形头像） |
| `lib/widgets/message_composer.dart` | 组件 | 底部输入栏、发送按钮、**发送按钮上方/右侧的 Rive 槽位** | 空文本不可发送；发送后清空输入；键盘弹起自适应 |
| `lib/widgets/search_field.dart` | 组件 | 顶部搜索框：输入、清除、防抖回调 | 至少 2 字符才请求，避免空关键字刷接口 |
| `lib/widgets/search_result_panel.dart` | 组件 | 搜索结果列表：会话名 + 发送者 + 摘要 + 时间，关键词高亮，点击跳转会话 | 关键词高亮用 `RichText` |
| `lib/widgets/empty_state.dart` | 组件 | 空状态通用容器（图标/文案/Rive 槽位） | 无会话、搜索无结果两种文案 |
| `lib/widgets/connection_banner.dart` | 组件 | 顶部提示：连接中 / 已断开，自动重连倒计时 | 由 `connection_controller` 驱动 |
| `lib/theme/app_theme.dart` | 主题 | 主色 `#07C160`、背景 `#F7F7F7`、AppBar 浅色、气泡配色、字体大小 | 统一圆角/间距，保证"类微信"观感 |
| `lib/utils/time_format.dart` | 工具 | 会话列表时间（今天 HH:mm / 昨天 / 周几 / 日期）、聊天页时间分隔 | 本地时区 `Asia/Shanghai` 展示，传输用 UTC 毫秒 |

---

## 4. 接口契约

### 4.1 通用约定

| 项 | 约定 |
|---|---|
| HTTP baseUrl | 默认 `http://10.0.2.2:8080`（Android 模拟器访问宿主）；Windows/Web 用 `http://localhost:8080` |
| WS url | 默认 `ws://10.0.2.2:8080/ws` |
| 地址替换方式 | 全部集中在 `lib/config/app_config.dart`，并支持 `--dart-define=API_BASE_URL=... --dart-define=WS_URL=...` 覆盖 |
| 鉴权 | 登录返回 `token`；HTTP 请求头 `Authorization: Bearer <token>`；WS 连接后**首帧发送 `auth`**（Web 端无法自定义连接头，统一走首帧鉴权，跨端一致） |
| 协议版本 | 信封 `v: 1` |
| 时间戳 | **UTC 毫秒整数**（`timestamp`），客户端只做展示格式化 |
| 消息 id | **字符串**（避免 JS/JSON 大整数精度丢失）；服务端主键需序列化为字符串 |
| 编码 | UTF-8 JSON；`content` 为纯文本（`contentType: "text"`），图片/语音预留不实现 |
| 错误结构 | `{"code": 非0, "message": "可展示文案"}`，`code=0` 表示成功 |

**WS 信封格式**

```json
// 客户端上行
{"v":1,"type":"chat.send","id":"c-1731060000000-1","ts":1731060000000,"data":{ }}
// 服务端响应/下行
{"v":1,"type":"chat.ack","replyTo":"c-1731060000000-1","code":0,"message":"ok","ts":1731060000123,"data":{ }}
```

| 信封字段 | 类型 | 说明 |
|---|---|---|
| `v` | int | 协议版本，固定 1 |
| `type` | string | 消息类型（见 4.2） |
| `id` | string | 请求 id（客户端生成，用于关联响应） |
| `replyTo` | string | 服务端响应指向的请求 `id`（仅响应帧） |
| `ts` | int | 发送时间（毫秒） |
| `code` / `message` | int / string | 结果码与描述，`0` 成功 |
| `data` | object | 业务负载 |

**统一错误码**

| code | 含义 | 客户端处理 |
|---|---|---|
| 0 | 成功 | — |
| 401 | 未登录 / token 失效 | 清 token，跳登录页 |
| 403 | 无权限访问该会话 | 提示"无权限"，关闭会话 |
| 404 | 会话/消息不存在 | 提示并刷新列表 |
| 409 | 消息重复（幂等命中） | 视为成功，用返回的服务端消息覆盖本地 |
| 500 | 服务端异常 | 消息标记 `failed`，可点重发 |

### 4.2 WebSocket 消息类型表

| 用途 | 方向 | `type` | 请求 `data` 字段 | 响应/推送 `data` 字段 | 备注 |
|---|---|---|---|---|---|
| 连接鉴权 | C→S | `auth` | `token` | — | 连接建立后 10s 内必须发送，否则服务端断开 |
| 鉴权结果 | S→C | `auth.ok` | — | `userId, userName, serverTime` | 客户端进入 `ready`，开始收发 |
| 鉴权失败 | S→C | `auth.error` | — | `code, message` | 关闭并跳登录页 |
| 心跳 | C→S | `ping` | `{}` | — | 每 25s 一次（应用层心跳，避免代理断连） |
| 心跳回应 | S→C | `pong` | — | `serverTime` | 连续 2 个周期无回应 → 主动重连 |
| 发送消息 | C→S | `chat.send` | `clientMsgId, conversationId, type, content, contentType` | — | `type`: `private`/`group`；`clientMsgId` 用于幂等与乐观更新 |
| 发送确认 | S→C | `chat.ack` | — | `clientMsgId, id, conversationId, timestamp, status` | 客户端把本地临时消息替换为服务端消息 |
| 新消息推送 | S→C | `chat.message` | — | 完整 `Message`（见 4.4） | 服务端已落库后的推送；客户端按 `id` 去重 |
| 已读上报 | C→S | `chat.read` | `conversationId, lastMessageId` | — | 进入会话/收到消息且页面可见时发送 |
| 已读回执 | S→C | `chat.read` | — | `conversationId, userId, upToMessageId, readAt` | 与上行同 `type`，按方向区分；群聊语义待确认 |
| 在线状态查询 | C→S | `presence.query` | `userIds:[string]` | — | 进入列表/详情时批量查询 |
| 在线状态结果 | S→C | `presence.state` | — | `items:[{userId, online, lastSeen}]` | — |
| 在线状态变更 | S→C | `presence.update` | — | `userId, online, lastSeen` | 服务端主动推送 |
| 输入中（可选） | C→S / S→C | `typing` | `conversationId, isTyping` / `conversationId, userId, isTyping` | 同左 | 默认不实现，仅预留 |
| 通用错误 | S→C | `error` | — | `replyTo, code, message` | 与 ack 失败二选一 |

### 4.3 HTTP 接口表

| 用途 | 方式 | 路径 | 请求字段 | 响应字段 | 备注 |
|---|---|---|---|---|---|
| 登录 | POST | `/api/auth/login` | `username, password` | `token, user{id,name,avatarUrl}` | 失败返回 401 + message |
| 当前用户 | GET | `/api/users/me` | — | `user{id,name,avatarUrl,online}` | 启动时校验 token |
| 修改资料 | PATCH | `/api/users/me` | `nickname?, avatarUrl?` | `user` | 个人页可选 |
| 会话列表 | GET | `/api/conversations` | `?type=all\|private\|group` | `items:[Conversation], total` | 含未读数与最后一条消息摘要 |
| 好友列表 | GET | `/api/contacts/friends` | — | `items:[User]` | 发起私聊用 |
| 群列表 | GET | `/api/contacts/groups` | — | `items:[Group]` | 发起群聊用 |
| 历史消息分页 | GET | `/api/messages` | `?conversationId=&before=<timestamp\|messageId>&limit=30` | `items:[Message], hasMore` | `before` 游标取当前最早一条的 `timestamp`/`id`；倒序返回，客户端反转渲染 |
| 关键词搜索 | GET | `/api/messages/search` | `?keyword=&conversationId=&limit=30&offset=0` | `items:[SearchHit], total` | 服务端 `LIKE` 或全文索引；默认全局搜索 |
| 建立私聊会话 | POST | `/api/conversations/private` | `peerId` | `Conversation` | **已实现**（Mock 与 HttpChatApi 同签名） |
| 新建群聊 | POST | `/api/groups` | `title, memberIds[]` | `Conversation` | **已实现**：服务端按成员创建群会话；Mock 直接写入内存并返回 |
| 群聊列表 | GET | `/api/groups` | — | `items:[Conversation]` | **已实现**（与新建群聊同路径，按方法区分） |
| 退出登录 | POST | `/api/auth/logout` | — | `{code:0}` | 可选，失败也本地登出 |
| 健康检查 | GET | `/api/health` | — | `{status:"ok", serverTime}` | 开发期配置自检用 |

### 4.4 客户端所需数据字段清单

| 用途 | 客户端需要的字段 | 服务端接口来源 |
|---|---|---|
| 登录 / 当前用户 | `token`；`user.id, user.name, user.avatarUrl`（可选 `online`） | `POST /api/auth/login`、`GET /api/users/me` |
| 发起消息（WS） | `clientMsgId, conversationId, type, content, contentType` | `chat.send`（服务端补 `senderId` 由 token 解析） |
| 发送确认 | `clientMsgId, id, conversationId, timestamp, status` | `chat.ack` |
| 接收消息 | `id, senderId, senderName, senderAvatarUrl?, conversationId, type, contentType, content, timestamp, status`（可选 `seq`） | `chat.message` |
| 拉历史消息 | `id, senderId, senderName, conversationId, type, contentType, content, timestamp`（可选 `status/seq/avatarUrl`） | `GET /api/messages` |
| 搜索聊天记录 | `messageId, conversationId, conversationTitle, type, senderId, senderName, content, timestamp` | `GET /api/messages/search` |
| 会话列表 | `conversationId, type, title, avatarUrl?, peerUserId?, memberCount?, lastMessage{id,content,timestamp,senderName}, unreadCount, updatedAt` | `GET /api/conversations` |
| 好友 / 群列表 | 好友：`id,name,avatarUrl,online,lastSeen`；群：`id,name,avatarUrl,memberCount` | `GET /api/contacts/friends`、`/api/contacts/groups` |
| 已读回执 | `conversationId, lastMessageId` → 回执 `upToMessageId, readAt` | `chat.read` |
| 在线状态 | `userId, online, lastSeen` | `presence.query/state/update` |

> **待确认（不要自创表结构）**：上表中 `avatarUrl`、`seq`、`contentType`、`unreadCount`、`lastSeen`、私聊会话 `title`（需服务端按对端昵称生成或客户端本地拼装）、搜索结果的 `conversationTitle`，若现有 MySQL 表缺列，请明确由服务端派生还是新增字段。Trae 只按本契约写客户端，**不设计 MySQL 表**。

---

## 5. Rive 动画接入方案

### 5.1 版本与 API 说明（重要）

`rive 0.14.11`（依赖 `rive_native`）是新一代运行时，**不再提供**旧教程中的 `RiveAnimation` 与 `StateMachineController`。等价能力为：

| 需求能力 | 旧 API（≤0.13） | 本方案使用（0.14.11） |
|---|---|---|
| 加载资源 | `RiveAnimation.asset(path)` | `File.asset(path, riveFactory: Factory.rive)` |
| 指定状态机 | `StateMachineController.fromArtboard(ab, name)` | `RiveWidgetController(file, stateMachineSelector: StateMachineSelector.byName(name))` |
| 触发输入 | `SMITrigger.fire()` / `SMIBool.value` | `controller.stateMachine.trigger(name)?.fire()` / `.boolean(name)?.value` / `.number(name)?.value` |
| 渲染 | `RiveAnimation` 组件 | `RiveWidget(controller: controller, fit: ...)` |

`main.dart` 需先执行 `await RiveNative.init();`（包内示例如此），失败时降级为占位。

> 若你已有基于旧 API 的代码/教程，可改为锁 `rive: ^0.13.x`；`RiveAnimationSlot` 的对外接口（`riveAssetPath` / `stateMachineName` / `inputs` / `onInit`）保持不变，只替换内部实现。**默认按 0.14.11 实施。**

### 5.2 占位与容错策略（核心要求）

1. **不生成 .riv**：本次只创建 `assets/rive/README_PLACE_RIV_HERE.md` 占位说明；两个 `.riv`（`send_burst.riv`、`empty_state.riv`）由你后续放入。
2. **pubspec 预先声明**（放入 .riv 后**无需再改** pubspec）：
   ```yaml
   flutter:
     assets:
       - assets/rive/
       - assets/rive/README_PLACE_RIV_HERE.md
   ```
3. **`RiveAnimationSlot` 行为**：
   - 异步尝试加载 `File.asset(path)`；成功 → 构建 `RiveWidget`；
   - 文件不存在 / 解码失败 / 状态机名不存在 / `RiveNative.init` 失败 → 显示占位框：
     `Rive 动画占位：请将 send_burst.riv 放入 assets/rive/`
   - 任何异常都被捕获，**不抛到 UI、不阻塞页面、不影响收发消息**；
   - 顶部可显示小字号提示（仅在 debug 模式），方便答辩说明"设计已预留"。
4. **对外接口（组件契约）**：
   ```dart
   class RiveAnimationSlot extends StatefulWidget {
     const RiveAnimationSlot({
       super.key,
       required this.riveAssetPath,        // 例：assets/rive/send_burst.riv
       this.stateMachineName,              // 例：SendMachine
       this.inputs = const {},             // 初始输入：trigger / boolean / number
       this.width,
       this.height,
       this.fit = BoxFit.contain,
       this.onInit,                        // RiveAnimationHandle 回调
       this.placeholderBuilder,            // 自定义占位（默认内置）
     });
   }

   // 页面通过句柄驱动动画，无需关心 Rive 是否就绪
   class RiveAnimationHandle {
     bool get isReady;
     void fireTrigger(String name);              // trigger: send
     void setBoolean(String name, bool value);   // boolean 输入（可选）
     void setNumber(String name, double value);  // number: progress（可选）
   }
   ```
   `inputs` 使用显式类型包装，避免 bool 到底是"布尔输入"还是"一次性 trigger"的歧义：
   ```dart
   sealed class RiveInputValue { }
   // RiveInputValue.trigger() / RiveInputValue.boolean(true) / RiveInputValue.number(0.6)
   ```

### 5.3 两处接入点（在方案中明确的预留位置）

| 页面 | 实际位置 | 调用方式 |
|---|---|---|
| 聊天页 | **全屏覆盖层**（`send_flight_overlay.dart` 经 `OverlayEntry` 插入，覆盖含 AppBar 的整个窗口） | 点击发送 → `_playSendAnimation()` → Rive 就绪后 `fireTrigger('send')`，450ms 后淡出移除 |
| 会话列表页 | 空状态区域（无会话时 200×200） | `initialBooleans: {'isEmpty': true}`，空列表时由 Rive 内部循环播放 |

> 两处均使用 `RiveAnimationSlot` 统一加载，页面代码不出现任何 `rive` 包导入，便于后续替换/移除。
> 登录页不接入 Rive 动画（按用户要求移除 `login_bot.riv`）。
> 发送动画的覆盖层方案是实施中按用户要求调整的结果：不再由 Flutter 控制飞机轨迹，而是遮罩 + `.riv` 自身全屏播放。

### 5.4 Rive 预留清单（严格按此表准备 .riv）

| 预留位置 | 文件路径/组件 | 期望的 .riv 文件名 | 建议状态机名 | 建议输入 | 触发时机 |
|---|---|---|---|---|---|
| 聊天页 | `lib/pages/chat_page.dart` / `message_composer.dart` → `RiveAnimationSlot` | `send_burst.riv`（已就绪） | `SendStateMachine`（实际） | `trigger: send`（ViewModel 触发器，经 AutoBind 驱动） | 点击发送并完成本地插入后 |
| 列表页 | `lib/pages/chat_list_page.dart` → `empty_state` 区域 | `empty_state.riv`（已就绪） | `EmptyStateMachine`（实际） | `boolean: isEmpty` | 会话列表为空时置 `true`（循环播放） |

### 5.5 给用户的动画制作建议

- **聊天页（send_burst.riv）**：一次性的"纸飞机从右下飞向左上"，时长 300–500ms。状态机 `SendStateMachine`，触发器 `send`（ViewModel 提供）。画板建议 16:10 左右、元素铺满画板，全屏播放时才能看出运动轨迹。
- **列表页（empty_state.riv）**：空聊天插画（飘浮气泡），状态机 `EmptyStateMachine`，输入 `isEmpty`（Boolean，置 true 后内部循环播放）。画板 400×400（组件显示 200×200）。
- **导出设置**：在 Rive 编辑器导出时勾选 *Runtime*（.riv），确保状态机名称与输入名称**完全使用上表的英文名**（大小写敏感）；导出后直接放入 `assets/rive/`。
- **许可**：若从社区下载，注意授权（用于课程演示通常可用，仍需保留署名/来源说明）。

### 5.6 接入后的替换流程（给用户的操作说明）

1. 将两个文件放入 `assets/rive/`；
2. 直接 `flutter pub get`；
3. `flutter run`（无需修改 `pubspec.yaml`）；
4. 若文件名/状态机名/输入名与上表不同，只需修改 `lib/config/rive_assets.dart` 中的常量，组件与页面无需改动。

---

## 6. 分步执行计划（8 个步骤均已落地）

> 每步结束都会运行 `flutter analyze`；涉及运行的步骤按当前可用设备（Android 模拟器 / Windows）执行。
> **当前状态：步骤 1–8 全部完成，Windows 与 Android 双端运行验证通过，`flutter analyze` 零告警。**

### 步骤 1：工程初始化与依赖
- `flutter create --org com.example --project-name im_app .`（平台：android, windows, web）
- 写入 `pubspec.yaml`：`flutter_riverpod / http / web_socket_channel / rive / intl`，声明 `assets/rive/` 与 README
- 建立 `assets/rive/README_PLACE_RIV_HERE.md`
- **验证**：`flutter pub get` 成功；`flutter analyze` 无错误；`flutter run` 显示临时首页（"IM Demo"）

### 步骤 2：主题、配置、模型
- `lib/config/*`、`lib/models/*`、`lib/theme/app_theme.dart`
- 每个模型提供 `fromJson/toJson`；`MessageStatus` 枚举（`sending/sent/delivered/read/failed`）
- **验证**：`flutter analyze` 通过；在临时调试页打印样例 JSON 解析结果（或写最小单测）后移除

### 步骤 3：Rive 槽位组件（先于业务页面）
- `lib/widgets/rive_animation_slot.dart` + `lib/config/rive_assets.dart` + README
- 在临时预览页放置 2 个槽位（分别对应两条 .riv 路径）
- **验证**：两个槽位均显示占位文字且无异常/无崩溃；`flutter run` 日志无 Rive 报错；放入任一 `.riv` 后刷新即正常渲染

### 步骤 4：HTTP 层 + 登录页
- `http_client.dart`、`auth_service.dart`、`auth_controller.dart`、`login_page.dart`
- 登录成功 → 存 token（**仅内存**，默认不持久化）→ 进入会话列表；失败/网络异常给 SnackBar
- **验证**：断网/错误密码显示错误；正确账号跳转；token 拼接进请求头（可用后端日志确认）

### 步骤 5：WebSocket 客户端
- `ws_client.dart`：连接 → `auth` 首帧 → `auth.ok` → `ready`；应用层心跳 25s；指数退避重连（1/2/4/8/16/30s + 抖动）；广播 `Stream<WsEvent>`
- `connection_controller.dart` + `connection_banner.dart`
- **验证**：启动后横幅显示"连接中→已连接"；手动停掉后端 → 显示"已断开，重连中"；恢复后端 → 自动重连并重新鉴权；应用不卡死

### 步骤 6：会话列表页 + 搜索
- `chat_api.dart`（会话/好友/群/搜索）、`conversation_controller.dart`、`chat_list_page.dart`、`conversation_tile.dart`、`search_field.dart`、`search_result_panel.dart`、空状态 Rive
- WS `chat.message` 到达时更新最后消息/未读数/排序
- **验证**：列表正常展示私聊+群聊；搜索输入停止 300ms 才发请求；结果关键词高亮；点击跳转对应 ChatPage；空列表显示 Rive 占位与文案

### 步骤 7：ChatPage（私聊 + 群聊 + 分页 + 乐观发送 + 已读）
- `chat_controller.dart`、`chat_page.dart`、`message_bubble.dart`、`message_composer.dart`、`time_format.dart`
- 发送：本地临时消息 `sending` → `chat.ack` 更新 `sent`；10s 无 ack → `failed`（可点重发）；`chat.message` 按 `id` 去重
- 历史：首次拉 30 条；上拉加载更早（`before` 游标）；到底显示"没有更多"
- 已读：会话可见时发送 `chat.read`；未读数置零
- **验证**：两个客户端（或两个账号）互发文本，延迟 < 1s；退出重进消息仍存在（来自服务端）；分页不重复/不丢失；群聊显示昵称**

### 步骤 8：个人页、打磨与验收自查
- `profile_page.dart`、`new_chat_sheet.dart`；退出登录清理 WS/token
- 按第 8 节评分点逐项自查；`flutter analyze` 零告警；录屏演示脚本
- **验证**：五个页面均可进入且无崩溃；两个 Rive 槽位在"无 .riv"时全部优雅降级；所有接口地址只出现在 `lib/config/`

---

## 7. 风险与待确认事项

### 7.1 风险清单

| # | 风险 | 影响 | 应对 |
|---|---|---|---|
| R1 | **Rive 文件需你自行准备**，Trae 不能生成/下载 `.riv` | 动画无法展示真实效果 | 只预留槽位 + 占位组件；放入文件即生效；代码不依赖文件存在 |
| R2 | **MySQL 表结构由你提供**，字段可能缺失（`seq/contentType/avatarUrl/unreadCount/lastSeen` 等） | 部分功能需降级或改接口 | 先按 4.4 契约写客户端；缺字段项按"可空/本地派生"处理，标注待确认 |
| R3 | **后端 WebSocket/HTTP 服务是否已有、地址与端口** | 无法联调 | 地址集中在 `app_config.dart`，支持 `--dart-define`；可先做 UI + 占位数据 |
| R4 | **客户端本地缓存是否要做** | 无离线能力 | 默认**不实现**（无 sqflite）；如需离线，单列方案并二次确认（见 7.3） |
| R5 | rive 版本差异：旧教程 API（`RiveAnimation`/`StateMachineController`）在新版不存在 | 照抄教程会编译失败 | 已按 0.14.11 新 API 设计；如你有旧版依赖需求则锁 `^0.13.x` |
| R6 | 网络环境：GitHub 不可达 | `flutter upgrade`、部分 Gradle 依赖下载失败 | 不升级 Flutter；优先 Windows/Web 运行；Android 首次构建可能需代理 |
| R7 | 平台地址差异：Android 模拟器需 `10.0.2.2`，真机需局域网 IP，Web 需后端 CORS | 连不上服务 | 文档 + `app_config.dart` 注释写清；Web 需服务端允许跨域与 WS |
| R8 | 群聊"已读"语义复杂（按成员已读人数） | 实现成本高 | 默认只做"本地未读清零 + 上送 lastMessageId"；群成员已读矩阵标为可选 |
| R9 | 消息 id 类型/时间戳单位不一致（int vs string、秒 vs 毫秒） | 排序错乱、去重失败 | 契约固定 string id + 毫秒 UTC；服务端需配合 |
| R10 | 图片/语音消息、消息撤回/删除 | 超出评分点 | 默认仅文本；`contentType` 预留，不实现 UI |

### 7.2 需要你确认的事项（逐项勾选）

- [ ] **Rive**：确认由你准备 `send_burst.riv / empty_state.riv` 并按 5.4 的状态机名与输入名导出；Trae 只创建占位组件与说明文件。
- [ ] **MySQL**：确认表结构与字段（尤其 4.4 中标注"待确认"的字段）由服务端提供；Trae 不建表、不直连数据库。
- [ ] **后端**：确认是否已有 WebSocket + HTTP 服务；若无，本次只交付客户端 + 契约，联调前使用空数据/占位。
- [ ] **地址**：确认服务端地址与端口（默认 `http://10.0.2.2:8080` / `ws://10.0.2.2:8080/ws` 是否符合你的环境）。
- [ ] **本地缓存**：确认是否**不做**本地缓存（默认不做）；若要做，另行确认方案。
- [ ] **运行平台**：确认演示平台（Android 模拟器 / Windows 桌面 / Chrome），以决定初始化哪些平台目录与联调地址。
- [ ] **Rive 版本**：确认使用 `rive ^0.14.11`（新 API）；如你已有 0.13 的 .riv 教程代码，改为 `^0.13.x`。
- [ ] **搜索范围**：确认全局搜索全部会话，还是仅当前会话内搜索（默认全局）。

### 7.3 可选：本地缓存方案（**待用户确认，默认不实现**）

> 默认：不建任何本地表；每次进入会话通过 HTTP 拉取服务端历史。

若确认需要离线体验，建议方案（仅在确认后实施）：

| 项 | 内容 |
|---|---|
| 目标 | 冷启动可查看最近 N 条消息与会话列表；断网可读不可发 |
| 存储 | `shared_preferences` 存 JSON 快照（会话列表 + 每个会话最近 50 条）**或** `sqflite` 单表 `local_messages`（仅缓存，不作为数据源） |
| 一致性 | 服务端 `id` 覆盖本地；进入会话先渲染缓存，再用 HTTP 结果替换 |
| 风险 | 增加复杂度、需处理迁移/清理策略；不影响评分点，故默认不做 |

---

## 8. 附：评分点对照（验收自查表）

| 评分点 | 落点 |
|---|---|
| 登录页 | `login_page.dart` + `POST /api/login`（登录页不接 Rive 动画） |
| 聊天页 | `chat_page.dart`（私聊/群聊复用）+ `message_bubble.dart` |
| 个人页 | `profile_page.dart`（含 Rive 预览入口、Mock 调试入口） |
| 好友/群聊列表页 | `chat_list_page.dart` + `new_chat_sheet.dart` |
| 私聊 + 群聊 | `chat.send` 的 `type` 字段 + 群聊气泡显示昵称/头像 |
| 新建群聊 | `create_group_page.dart` + `POST /api/groups` |
| 消息提示 | 未读角标、`connection_banner`、发送失败状态、搜索无结果提示 |
| 聊天记录保存与搜索 | 服务端 MySQL 落库 + `GET /api/messages` 分页 + `/api/messages/search` |
| 原创 Rive 动画交互 | `send_flight_overlay.dart`（全屏遮罩）+ `rive_animation_slot.dart`（空状态） |
| UI 样式与布局 | `app_theme.dart` 类微信配色与气泡布局 |

---

## 9. 当前状态与后续

- 第 6 节 8 个步骤已全部完成，客户端功能闭环可演示（详见《项目说明与四人分工》第四章「各功能演示方法」）。
- 第 7.2 节的确认项已按“全部默认”执行：默认 Mock 模式、不做本地缓存、仅文本消息、全局搜索。
- **剩余待办**：
  1. 真实后端 + MySQL 建表，按 4.4 字段清单实现，然后以 `USE_MOCK=false` 联调；
  2. 服务端需补齐 `POST /api/groups`（新建群聊）与 `GET /api/groups`（群列表）；
  3. 若需跨重启保留演示数据，只能落在服务端或另议本地缓存方案（第 7.3 节）。
