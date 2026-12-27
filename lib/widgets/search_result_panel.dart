import 'package:flutter/material.dart';

import '../models/conversation.dart';
import '../models/search_hit.dart';
import '../theme/app_theme.dart';
import '../utils/time_format.dart';

/// 搜索结果列表：会话名 + 发送者 + 摘要 + 时间，关键词高亮。
class SearchResultPanel extends StatelessWidget {
  const SearchResultPanel({
    super.key,
    required this.keyword,
    required this.hits,
    required this.searching,
    required this.onTap,
  });

  final String keyword;
  final List<SearchHit> hits;
  final bool searching;
  final ValueChanged<SearchHit> onTap;

  @override
  Widget build(BuildContext context) {
    if (searching) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.4));
    }
    if (hits.isEmpty) {
      return Center(
        child: Text(
          '没有找到与「$keyword」相关的名字或聊天记录',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
      );
    }

    return Container(
      color: Colors.white,
      child: ListView.separated(
        itemCount: hits.length,
        separatorBuilder: (_, _) => const Divider(indent: 16, endIndent: 16),
        itemBuilder: (context, index) {
          final hit = hits[index];
          return InkWell(
            onTap: () => onTap(hit),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: hit.type == ConversationType.group
                              ? const Color(0xFFEAF2FF)
                              : const Color(0xFFE8F8EE),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          hit.conversationTitle,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${hit.senderName} · ${TimeFormat.conversationTime(hit.timestamp)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  _HighlightedText(text: hit.content, keyword: keyword),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HighlightedText extends StatelessWidget {
  const _HighlightedText({required this.text, required this.keyword});

  final String text;
  final String keyword;

  @override
  Widget build(BuildContext context) {
    final normalized = keyword.toLowerCase();
    final lowerText = text.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;

    while (normalized.isNotEmpty) {
      final index = lowerText.indexOf(normalized, start);
      if (index < 0) break;
      if (index > start) {
        spans.add(TextSpan(text: text.substring(start, index)));
      }
      spans.add(
        TextSpan(
          text: text.substring(index, index + normalized.length),
          style: const TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      start = index + normalized.length;
    }
    if (start < text.length) spans.add(TextSpan(text: text.substring(start)));

    return Text.rich(
      TextSpan(
        style: const TextStyle(
          fontSize: 14,
          color: AppColors.textPrimary,
          height: 1.3,
        ),
        children: spans.isEmpty ? [TextSpan(text: text)] : spans,
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
