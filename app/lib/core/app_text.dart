// 앱 공통 글자 스타일을 정의하는 파일이다.
// This file defines the common text style of the app.

import 'package:flutter/material.dart';

import 'app_colors.dart';

// 본문 폰트 이름
const String appFontFamily = 'Pretendard';

// 크기, 굵기, 색을 받아 공통 글자 스타일 생성
TextStyle appText(
  double size, {
  FontWeight weight = FontWeight.w400,
  Color color = AppColors.textPrimary,
}) {
  return TextStyle(
    fontFamily: appFontFamily,
    fontSize: size,
    fontWeight: weight,
    color: color,
  );
}
