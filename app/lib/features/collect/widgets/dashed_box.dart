// 점선 테두리 상자를 정의하는 파일이다.
// This file defines the box with a dashed border.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/app_colors.dart';

// 추가 영역에 쓰는 점선 상자
class DashedBox extends StatelessWidget {
  const DashedBox({
    super.key,
    required this.height,
    required this.child,
    this.onTap,
    this.fillColor,
    this.borderColor = AppColors.dashed,
  });

  final double height;
  final Widget child;
  final VoidCallback? onTap;
  final Color? fillColor;
  final Color borderColor;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Material(
      color: fillColor ?? Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: _DashedBorderPainter(borderColor),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

// 점선 테두리 페인터
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter(this.color);

  final Color color;

  // 캔버스에 그리기
  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(12),
    ).deflate(0.6);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(
          metric.extractPath(d, math.min(d + 5, metric.length)),
          paint,
        );
        d += 9;
      }
    }
  }

  // 다시 그릴지 판단
  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}
