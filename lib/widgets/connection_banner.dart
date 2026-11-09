import 'package:flutter/material.dart';

import '../models/ws_event.dart';
import '../theme/app_theme.dart';

/// 顶部连接状态横幅：连接中 / 重连中 / 已断开时显示。
class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({super.key, required this.status});

  final ConnectionStatus status;

  @override
  Widget build(BuildContext context) {
    if (status == ConnectionStatus.connected) return const SizedBox.shrink();

    final reconnecting =
        status == ConnectionStatus.reconnecting ||
        status == ConnectionStatus.connecting;

    return Container(
      width: double.infinity,
      color: reconnecting ? const Color(0xFFFFF6E5) : const Color(0xFFFFECEC),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (reconnecting)
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 1.6,
                color: Color(0xFFB47B00),
              ),
            )
          else
            const Icon(Icons.wifi_off, size: 13, color: AppColors.danger),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              status.label,
              style: TextStyle(
                fontSize: 12,
                color: reconnecting
                    ? const Color(0xFF8A6300)
                    : AppColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
