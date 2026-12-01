// 선택한 사진 요약 카드를 담당하는 파일이다.
// This file handles the card summarizing the selected photos.

import 'package:flutter/material.dart';

import '../../../core/app_colors.dart';
import '../../../core/app_text.dart';
import 'dashed_box.dart';
import '../collect_data.dart';
import 'picked_photo_image.dart';
import 'section_card.dart';

// 사진 카드
class PhotoSection extends StatelessWidget {
  const PhotoSection({
    super.key,
    required this.photoCount,
    required this.namedCount,
    required this.onPick,
    required this.photos,
    this.onRemove,
    this.enabled = true,
  });

  final int photoCount;
  final int namedCount;
  final VoidCallback onPick;
  final List<PickedPhoto> photos;
  // 선택 순서 기준 사진 선택 취소
  final ValueChanged<int>? onRemove;
  // 대화방이 없으면 false, 선택 영역 비활성
  final bool enabled;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final hasPhotos = photoCount > 0;
    return SectionCard(
      label: 'PHOTO',
      title: '사진',
      icon: Icons.image_outlined,
      badgeText: hasPhotos ? '$photoCount장 가져옴' : '아직 없음',
      badgeDone: hasPhotos,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: hasPhotos ? _buildCollected() : _buildEmpty(),
      ),
    );
  }

  // 사진이 없을 때의 선택 영역
  Widget _buildEmpty() {
    return DashedBox(
      height: 132,
      fillColor: AppColors.pickAreaBg,
      onTap: enabled ? onPick : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: const Icon(Icons.add_rounded, size: 24, color: AppColors.accent),
          ),
          const SizedBox(height: 10),
          Text('사진 선택하기', style: appText(14, weight: FontWeight.w700, color: AppColors.accent)),
          const SizedBox(height: 4),
          Text(enabled ? '선택 사항이에요. 인물 사진을 골라주세요' : '대화방을 먼저 추가해 주세요', style: appText(10.5, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  // 사진이 있을 때의 썸네일과 요약
  Widget _buildCollected() {
    final shown = photos.take(4).toList();
    final rest = photoCount - shown.length;
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < shown.length; i++) ...[
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PickedPhotoImage(photo: shown[i], radius: 10),
                      // 오른쪽 위 선택 취소 버튼
                      if (enabled && onRemove != null)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: _RemoveButton(onTap: () => onRemove!(i)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            if (rest > 0) Expanded(child: _Thumb(color: AppColors.tileBg, label: '+$rest')),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: AppColors.rowBg, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('사진 $photoCount장', style: appText(13, weight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('이름 입력 $namedCount / $photoCount장', style: appText(11, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const Icon(Icons.check_circle_rounded, size: 20, color: AppColors.success),
            ],
          ),
        ),
        const SizedBox(height: 10),
        DashedBox(
          height: 44,
          onTap: onPick,
          child: Text('+ 사진 추가', style: appText(13, weight: FontWeight.w700, color: AppColors.accent)),
        ),
      ],
    );
  }
}

// 썸네일 위 선택 취소 버튼
class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onTap});

  final VoidCallback onTap;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), shape: BoxShape.circle),
          child: const Icon(Icons.close_rounded, size: 16, color: Colors.white),
        ),
      ),
    );
  }
}

// 썸네일 칸
class _Thumb extends StatelessWidget {
  const _Thumb({required this.color, this.label});

  final Color color;
  final String? label;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
        alignment: Alignment.center,
        child: label == null
            ? const Icon(Icons.person_rounded, size: 22, color: Colors.white)
            : Text(label!, style: appText(12, weight: FontWeight.w700, color: AppColors.accent)),
      ),
    );
  }
}
