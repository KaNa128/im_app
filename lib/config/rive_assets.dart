/// Rive 动画资源与状态机/输入名称常量。
///
/// 用户把 .riv 放进 assets/rive/ 后，如果文件名或状态机名不同，
/// 只需要修改本文件，其它代码无需改动。
class RiveAssets {
  RiveAssets._();

  // ---------- 聊天页：发送消息微交互 ----------
  static const String sendBurst = 'assets/rive/send_burst.riv';
  static const String sendMachine = 'SendStateMachine';
  static const String sendTrigger = 'send';

  // ---------- 会话列表：空状态插画 ----------
  static const String emptyState = 'assets/rive/empty_state.riv';
  static const String emptyMachine = 'EmptyStateMachine';
  static const String emptyIsEmpty = 'isEmpty';
}
