// 시작 화면 배경을 담당하는 파일이다.
// This file handles the background of the start screen.

import 'package:flutter/material.dart';

import '../../../core/app_colors.dart';

// 그라데이션 배경과 장식
class StartBackground extends StatelessWidget {
  const StartBackground({super.key, required this.child});

  final Widget child;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.startTop, AppColors.startBottom],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 빛 번짐 효과
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.25),
                radius: 0.75,
                colors: [
                  AppColors.startGlow.withValues(alpha: 0.45),
                  AppColors.startGlow.withValues(alpha: 0),
                ],
              ),
            ),
          ),
          const CustomPaint(painter: _DecorationPainter()),
          child,
        ],
      ),
    );
  }
}

// 물결과 점 페인터
class _DecorationPainter extends CustomPainter {
  const _DecorationPainter();

  // 캔버스에 그리기
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final top = Path()
      ..moveTo(w * 0.06, h * 0.03)
      ..cubicTo(w * 0.35, 0, w * 0.65, h * 0.07, w * 0.96, h * 0.02)
      ..cubicTo(w * 1.0, h * 0.2, w * 0.93, h * 0.45, w * 0.98, h * 0.68)
      ..cubicTo(w * 0.7, h * 0.76, w * 0.3, h * 0.62, w * 0.02, h * 0.7)
      ..cubicTo(w * 0.08, h * 0.4, w * 0.0, h * 0.2, w * 0.06, h * 0.03)
      ..close();
    // 아래로 갈수록 투명 처리
    canvas.drawPath(
      top,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.10),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h * 0.7)),
    );

    final bottom = Path()
      ..moveTo(0, h * 0.74)
      ..cubicTo(w * 0.25, h * 0.68, w * 0.7, h * 0.8, w, h * 0.72)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
        bottom, Paint()..color = Colors.black.withValues(alpha: 0.10));

    final dot = Paint()..color = Colors.white.withValues(alpha: 0.45);
    canvas.drawCircle(Offset(w * 0.09, h * 0.32), 4.5, dot);
    canvas.drawCircle(Offset(w * 0.92, h * 0.28), 4, dot);
    canvas.drawCircle(Offset(w * 0.9, h * 0.45), 4, dot);
    canvas.drawCircle(Offset(w * 0.10, h * 0.58), 4, dot);
  }

  // 다시 그릴지 판단
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
