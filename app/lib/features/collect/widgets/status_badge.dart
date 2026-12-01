// 카드의 상태 배지를 정의하는 파일이다.
// This file defines the status badge of a card.

import 'package:flutter/material.dart';

import '../../../core/app_colors.dart';
import '../../../core/app_text.dart';

// 상태 표시 배지
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.done});

  final String label;
  // true면 완료, false면 없음
  final bool done;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: done ? AppColors.successBg : AppColors.badgeGrayBg,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Text(
        label,
        style: appText(
          10.5,
          weight: FontWeight.w700,
          color: done ? AppColors.success : AppColors.textSecondary,
        ),
      ),
    );
  }
}
