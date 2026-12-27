import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/appearance_controller.dart';
import '../theme/app_theme.dart';

/// 聊天背景选择：屏幕居中的弹窗，直接预览壁纸图片。
Future<void> showBackgroundPicker(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _BackgroundPickerDialog(),
  );
}

class _BackgroundPickerDialog extends ConsumerWidget {
  const _BackgroundPickerDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appearanceControllerProvider);
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: 372,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '聊天背景',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    iconSize: 18,
                    visualDensity: VisualDensity.compact,
                    color: AppColors.textTertiary,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final preset in AppBackgroundPreset.values) ...[
                    if (preset != AppBackgroundPreset.values.first)
                      const SizedBox(width: 10),
                    Expanded(
                      child: _BackgroundPreview(
                        preset: preset,
                        selected: preset == current,
                        onTap: () {
                          ref
                              .read(appearanceControllerProvider.notifier)
                              .select(preset);
                          Navigator.of(context).pop();
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                '选中后立即生效，壁纸铺满整个聊天界面。',
                style: TextStyle(fontSize: 11, color: AppColors.textTertiary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BackgroundPreview extends StatelessWidget {
  const _BackgroundPreview({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final AppBackgroundPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Column(
        children: [
          Container(
            height: 158,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.divider,
                width: selected ? 2 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(preset.asset, fit: BoxFit.cover),
                if (selected)
                  Align(
                    alignment: Alignment.topRight,
                    child: Container(
                      margin: const EdgeInsets.all(6),
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check,
                        size: 12,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            preset.label,
            style: TextStyle(
              fontSize: 12,
              color: selected ? AppColors.primary : AppColors.textSecondary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
