// 메인 화면 상단 영역을 담당하는 파일이다.
// This file handles the header of the main screen.

import 'package:flutter/material.dart';

import '../../../core/app_colors.dart';
import '../../../core/app_text.dart';
import '../../search/search_panel.dart';
import 'circle_icon_button.dart';

// 메뉴, 제목, 검색 버튼 상단 줄
class MainHeader extends StatelessWidget {
  const MainHeader({super.key, required this.title});

  final String title;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const CircleIconButton(icon: Icons.menu_rounded, iconColor: AppColors.textPrimary),
        const SizedBox(width: 16),
        Expanded(child: Text(title, style: appText(22, weight: FontWeight.w700))),
        CircleIconButton(icon: Icons.search_rounded, iconColor: AppColors.accent, onPressed: () => openSearchPanel(context)),
      ],
    );
  }
}
