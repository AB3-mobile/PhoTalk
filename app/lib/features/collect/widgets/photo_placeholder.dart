// 사진 대신 보여 주는 그림 칸을 정의하는 파일이다.
// This file defines the placeholder shown instead of a photo.

import 'package:flutter/material.dart';

// 사진 대체 그림 칸
class PhotoPlaceholder extends StatelessWidget {
  const PhotoPlaceholder({
    super.key,
    required this.variant,
    this.radius = 12,
    this.dim = false,
  });

  final int variant;
  final double radius;
  // true면 어둡게 표시
  final bool dim;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final blue = variant.isEven;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: blue
                    ? const [Color(0xFFDDE3FB), Color(0xFFB9C6F4)]
                    : const [Color(0xFFD6F2F6), Color(0xFFA9D9EA)],
              ),
            ),
          ),
          const CustomPaint(painter: _ScenePainter()),
          if (dim) const ColoredBox(color: Color(0x661E2A4A)),
        ],
      ),
    );
  }
}

// 해와 산 페인터
class _ScenePainter extends CustomPainter {
  const _ScenePainter();

  // 캔버스에 그리기
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xCCFFFFFF);
    final w = size.width;
    final h = size.height;
    canvas.drawCircle(Offset(w * 0.72, h * 0.28), w * 0.1, paint);

    final mountain = Path()
      ..moveTo(w * 0.08, h * 0.82)
      ..lineTo(w * 0.36, h * 0.46)
      ..lineTo(w * 0.62, h * 0.82)
      ..close();
    canvas.drawPath(mountain, paint);

    final small = Path()
      ..moveTo(w * 0.45, h * 0.82)
      ..lineTo(w * 0.68, h * 0.54)
      ..lineTo(w * 0.92, h * 0.82)
      ..close();
    canvas.drawPath(small, paint);
  }

  // 다시 그릴지 판단
  @override
  bool shouldRepaint(covariant _ScenePainter oldDelegate) => false;
}
