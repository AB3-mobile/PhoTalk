// 더미 JSON 파일을 읽어오는 파일이다.
// This file loads the dummy JSON files.

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

// assets/mock 폴더의 JSON 읽기와 디코딩
Future<dynamic> loadMockJson(String name) async {
  final text = await rootBundle.loadString('assets/mock/$name.json');
  return jsonDecode(text);
}
