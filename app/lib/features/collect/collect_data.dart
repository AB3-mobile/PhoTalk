// 수집 화면에서 쓰는 자료 형태와 표시 형식을 모은 파일이다.
// This file collects the data types and formatters used by the collection screens.

import 'dart:typed_data';

import '../../domain/models/chat_preview.dart';

// 천 단위 쉼표 추가
String formatCount(int n) {
  return n.toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (m) => ',',
      );
}

// 날짜를 2026.09.07 형식으로 변환
String formatDate(DateTime d) =>
    '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

// 연도 없는 09.07 형식으로 변환
String formatShortDate(DateTime d) =>
    '${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

// 파일 크기를 단위 문자열로 변환
String formatSize(int bytes) {
  if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '$bytes B';
}

// 대화방 삭제 신호
const String kDeleteChat = 'delete-chat';

// 끌어다 놓은 파일
class DroppedFile {
  const DroppedFile({required this.name, required this.bytes});

  final String name;
  final List<int> bytes;
}

// 추가 화면에서 확정한 대화방
class PickedChat {
  const PickedChat({required this.preview, required this.displayName});

  final ChatPreview preview;
  final String displayName;
}

// 선택한 사진 한 장
class PickedPhoto {
  const PickedPhoto({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

// 서버가 받는 사진 확장자
const List<String> kPhotoExtensions = ['jpg', 'jpeg', 'png', 'webp', 'bmp', 'heic', 'heif'];
