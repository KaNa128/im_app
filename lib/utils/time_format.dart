import 'package:intl/intl.dart';

/// 时间格式化：会话列表时间、消息时间、时间分隔。
class TimeFormat {
  TimeFormat._();

  static final DateFormat _hourMinute = DateFormat('HH:mm');

  static const List<String> _weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

  /// 会话列表右侧时间：今天 HH:mm / 昨天 / 周X / M月d日 / yyyy/M/d。
  static String conversationTime(int timestamp) {
    if (timestamp <= 0) return '';
    final time = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(time.year, time.month, time.day);
    final diffDays = today.difference(day).inDays;

    if (diffDays == 0) return _hourMinute.format(time);
    if (diffDays == 1) return '昨天';
    if (diffDays > 1 && diffDays < 7) return _weekdays[time.weekday - 1];
    if (time.year == now.year) return '${time.month}月${time.day}日';
    return '${time.year}/${time.month}/${time.day}';
  }

  /// 聊天页时间分隔：今天 HH:mm / 昨天 HH:mm / 周X HH:mm / M月d日 HH:mm。
  static String messageDivider(int timestamp) {
    if (timestamp <= 0) return '';
    final time = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final hm = _hourMinute.format(time);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(time.year, time.month, time.day);
    final diffDays = today.difference(day).inDays;

    if (diffDays == 0) return hm;
    if (diffDays == 1) return '昨天 $hm';
    if (diffDays > 1 && diffDays < 7) {
      return '${_weekdays[time.weekday - 1]} $hm';
    }
    if (time.year == now.year) return '${time.month}月${time.day}日 $hm';
    return '${time.year}/${time.month}/${time.day} $hm';
  }

  /// 气泡旁时间：HH:mm。
  static String bubbleTime(int timestamp) {
    if (timestamp <= 0) return '';
    return _hourMinute.format(DateTime.fromMillisecondsSinceEpoch(timestamp));
  }

  /// 两条消息间隔超过 5 分钟时显示时间分隔。
  static bool needDivider(int previousTimestamp, int currentTimestamp) {
    if (previousTimestamp <= 0) return true;
    return (currentTimestamp - previousTimestamp).abs() >
        const Duration(minutes: 5).inMilliseconds;
  }
}
