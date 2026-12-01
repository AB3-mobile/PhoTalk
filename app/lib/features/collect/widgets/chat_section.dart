// 가져온 대화방 목록 카드를 담당하는 파일이다.
// This file handles the card listing the imported chatrooms.

import 'package:flutter/material.dart';

import '../../../core/app_colors.dart';
import '../../../core/app_text.dart';
import '../collect_data.dart';
import 'dashed_box.dart';
import 'section_card.dart';

// 대화방 카드
class ChatSection extends StatelessWidget {
  const ChatSection({
    super.key,
    required this.chats,
    required this.onAdd,
    this.onTapChat,
    this.progressText,
    this.dragging = false,
  });

  final List<PickedChat> chats;
  final VoidCallback onAdd;
  final void Function(int index)? onTapChat;
  final String? progressText;
  final bool dragging;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return SectionCard(
      label: 'TALK',
      title: '대화',
      icon: Icons.chat_bubble_outline_rounded,
      badgeText: chats.isEmpty ? '아직 없음' : '${chats.length}개 가져옴',
      badgeDone: chats.isNotEmpty,
      child: Column(
        children: [
          for (var i = 0; i < chats.length; i++) ...[
            _ChatRow(chat: chats[i], onTap: onTapChat == null ? null : () => onTapChat!(i)),
            const SizedBox(height: 8),
          ],
          DashedBox(
            height: 44,
            onTap: progressText == null ? onAdd : null,
            fillColor: dragging ? AppColors.pickAreaBg : null,
            borderColor: dragging ? AppColors.accent : AppColors.dashed,
            child: progressText == null
                ? Text(dragging ? '여기에 놓아 주세요' : '+ 대화방 추가', style: appText(13, weight: FontWeight.w700, color: AppColors.accent))
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                      Text(progressText!, style: appText(12, color: AppColors.textSecondary)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

// 대화방 한 줄
class _ChatRow extends StatelessWidget {
  const _ChatRow({required this.chat, this.onTap});

  final PickedChat chat;
  final VoidCallback? onTap;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.rowBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
      // 이름이 길면 높이 확장
      constraints: const BoxConstraints(minHeight: 56),
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(chat.displayName, style: appText(13, weight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  '참여자 ${chat.preview.participants.length}명 · 메시지 ${formatCount(chat.preview.messageCount)}개',
                  style: appText(11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.chevron),
        ],
      ),
        ),
      ),
    );
  }
}
