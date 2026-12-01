// 선택한 사진을 화면에 표시하는 파일이다.
// This file displays a picked photo.

import 'package:flutter/material.dart';

import '../../../core/app_colors.dart';
import '../collect_data.dart';

// 사진 표시, 지원하지 않는 형식은 아이콘으로 대체
class PickedPhotoImage extends StatelessWidget {
  const PickedPhotoImage({
    super.key,
    required this.photo,
    this.radius = 12,
    this.dim = false,
  });

  final PickedPhoto photo;
  final double radius;
  // true면 어둡게 표시
  final bool dim;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(
            photo.bytes,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            // 메모리 절약을 위해 작게 디코딩
            cacheWidth: 600,
            errorBuilder: (_, _, _) => const ColoredBox(
              color: AppColors.tileBg,
              child: Center(child: Icon(Icons.image_outlined, color: AppColors.accent)),
            ),
          ),
          if (dim) const ColoredBox(color: Color(0x661E2A4A)),
        ],
      ),
    );
  }
}
