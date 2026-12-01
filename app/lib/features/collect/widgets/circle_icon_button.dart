// 둥근 아이콘 버튼을 정의하는 파일이다.
// This file defines the circular icon button.

import 'package:flutter/material.dart';

// 메뉴와 검색에 쓰는 둥근 버튼
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.iconColor,
    this.onPressed,
  });

  final IconData icon;
  final Color iconColor;
  final VoidCallback? onPressed;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, size: 22, color: iconColor),
        ),
      ),
    );
  }
}
