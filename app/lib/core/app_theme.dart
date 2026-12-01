// 앱 공통 테마를 만드는 파일이다.
// This file builds the common theme of the app.

import 'package:flutter/material.dart';

// 공통 테마 생성
ThemeData buildAppTheme() {
  return ThemeData(
    useMaterial3: true,
    colorSchemeSeed: Colors.indigo,
  );
}
