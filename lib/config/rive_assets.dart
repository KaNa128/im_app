/// Rive 动画资源与状态机/输入名称常量。
///
/// 用户把 .riv 放进 assets/rive/ 后，如果文件名或状态机名不同，
/// 只需要修改本文件，其它代码无需改动。
class RiveAssets {
  RiveAssets._();

  // ---------- 登录页：登录成功反馈 ----------
  static const String loginBot = 'assets/rive/login_bot.riv';
  static const String loginMachine = 'LoginMachine';
  static const String loginSuccessTrigger = 'login_success';

  // ---------- 聊天页：发送消息微交互 ----------
  static const String sendBurst = 'assets/rive/send_burst.riv';
  static const String sendMachine = 'SendMachine';
  static const String sendTrigger = 'send';

  // ---------- 会话列表：空状态插画 ----------
  static const String emptyState = 'assets/rive/empty_state.riv';
  static const String emptyMachine = 'EmptyMachine';
  static const String emptyIsEmpty = 'isEmpty';
}
