// 인물 아바타를 정의하는 파일이다.
// This file defines the person avatar.

import 'package:flutter/material.dart';

// 번호에 따라 색이 바뀌는 아바타
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.index, this.size = 44});

  final int index;
  final double size;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    const palettes = [
      [Color(0xFFC7D2FA), Color(0xFF9CAEF0)],
      [Color(0xFFBDE6DC), Color(0xFF8CC7B8)],
      [Color(0xFFD9CCF5), Color(0xFFB4A0EA)],
    ];
    final colors = palettes[index % palettes.length];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Icon(Icons.person_rounded, size: size * 0.55, color: Colors.white),
    );
  }
}
