// 서버 접속 주소를 정하는 파일이다.
// This file decides the server address the app connects to.

import 'package:flutter/foundation.dart' show kIsWeb;

// 실행 시 변경: flutter run --dart-define=API_BASE_URL=http://192.168.0.5
const String _override = String.fromEnvironment('API_BASE_URL');

// 웹은 localhost, 안드로이드 에뮬레이터는 PC를 가리키는 10.0.2.2 사용
// 실제 폰과 iOS 시뮬레이터는 dart-define으로 PC IP 지정 필요
String get apiBaseUrl {
  if (_override.isNotEmpty) return _override;
  return kIsWeb ? 'http://localhost' : 'http://10.0.2.2';
}
