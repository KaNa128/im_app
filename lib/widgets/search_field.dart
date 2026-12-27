import 'dart:async';

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../theme/app_theme.dart';

/// 顶部搜索框：300ms 防抖后回调（最少 2 个字符才发起请求）。
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.onChanged,
    this.hintText = '搜索聊天记录',
    this.debounce = AppConfig.searchDebounce,
  });

  final ValueChanged<String> onChanged;
  final String hintText;
  final Duration debounce;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  final TextEditingController _controller = TextEditingController();
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _handleChanged(String value) {
    setState(() {});
    _timer?.cancel();
    _timer = Timer(widget.debounce, () {
      // 中文输入法还在拼写（如 nihao）时先不搜，等汉字上屏后再搜。
      if (_controller.value.composing.isValid) return;
      final keyword = value.trim();
      if (keyword.isEmpty) {
        widget.onChanged('');
        return;
      }
      // 中文一个字也要能搜到，例如「好」。
      widget.onChanged(keyword);
    });
  }

  void _clear() {
    _timer?.cancel();
    _controller.clear();
    setState(() {});
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: SizedBox(
        height: 36,
        child: TextField(
          controller: _controller,
          onChanged: _handleChanged,
          textInputAction: TextInputAction.search,
          onSubmitted: (value) {
            _timer?.cancel();
            if (value.trim().isNotEmpty) widget.onChanged(value.trim());
          },
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            hintText: widget.hintText,
            hintStyle: const TextStyle(
              fontSize: 13,
              color: AppColors.textTertiary,
            ),
            prefixIcon: const Icon(
              Icons.search,
              size: 18,
              color: AppColors.textSecondary,
            ),
            suffixIcon: _controller.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(
                      Icons.cancel,
                      size: 17,
                      color: AppColors.textTertiary,
                    ),
                    onPressed: _clear,
                    splashRadius: 16,
                  ),
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ),
    );
  }
}
