// 화면 하단의 다음 버튼을 정의하는 파일이다.
// This file defines the bottom next button.

import 'package:flutter/material.dart';

import '../../../core/app_colors.dart';
import '../../../core/app_text.dart';

// 비활성 상태를 지원하는 하단 버튼
class NextButton extends StatelessWidget {
  const NextButton({
    super.key,
    required this.enabled,
    required this.onPressed,
    this.label = '다음',
  });

  final bool enabled;
  final VoidCallback onPressed;
  final String label;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        color: enabled ? null : AppColors.disabled,
        gradient: enabled
            ? const LinearGradient(colors: [AppColors.buttonStart, AppColors.primary])
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: enabled ? onPressed : null,
          child: Center(
            child: Text(label, style: appText(15, weight: FontWeight.w700, color: Colors.white)),
          ),
        ),
      ),
    );
  }
}
