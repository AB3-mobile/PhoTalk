// 서버 POST 요청과 날짜 변환을 공통으로 처리하는 파일이다.
// This file handles shared server POST requests and date formatting.

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/api_config.dart';

// JSON을 POST로 보내고 한글 깨짐 없이 응답 해석
Future<dynamic> apiPost(String path, Map<String, dynamic> body) async {
  final res = await http.post(
    Uri.parse('$apiBaseUrl$path'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode(body),
  );
  if (res.statusCode != 200) throw Exception('$path 요청 실패 (${res.statusCode})');
  return jsonDecode(utf8.decode(res.bodyBytes));
}

// 날짜를 서버 형식 2026-03-01 문자열로 변환
String apiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
