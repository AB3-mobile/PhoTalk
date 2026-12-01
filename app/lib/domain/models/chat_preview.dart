// 업로드 전 대화 파일 미리보기의 형태를 정의하는 파일이다.
// This file defines the preview model of a chat file before upload.

// 참여자, 기간, 메시지 수를 담은 업로드 전 미리보기
class ChatPreview {
  const ChatPreview({
    required this.fileName,
    required this.sizeBytes,
    required this.content,
    required this.suggestedName,
    required this.participantCounts,
    required this.start,
    required this.end,
    required this.messageCount,
  });

  final String fileName;
  final int sizeBytes;
  final String content;
  // 서버가 추측한 대화방 이름, 앱 표시 이름의 기본값
  final String suggestedName;
  // 참여자 이름별 메시지 수
  final Map<String, int> participantCounts;
  final DateTime? start;
  final DateTime? end;
  final int messageCount;

  // 서버 응답과 파일 정보로 미리보기 생성
  factory ChatPreview.fromJson(
    Map<String, dynamic> json, {
    required String fileName,
    required int sizeBytes,
    required String content,
  }) {
    final people = (json['participants'] as List? ?? []).cast<Map<String, dynamic>>();
    return ChatPreview(
      fileName: fileName,
      sizeBytes: sizeBytes,
      content: content,
      suggestedName: json['room_name'] as String? ?? fileName,
      participantCounts: {
        for (final p in people) p['name'] as String: p['message_count'] as int? ?? 0,
      },
      start: _date(json['start_date']),
      end: _date(json['end_date']),
      messageCount: json['message_count'] as int? ?? 0,
    );
  }

  // 메시지를 한 개 이상 읽으면 성공 판정
  bool get ok => messageCount > 0 && start != null && end != null;

  // 메시지를 많이 보낸 순서의 참여자 이름 목록
  List<String> get participants {
    final names = participantCounts.keys.toList();
    names.sort((a, b) => participantCounts[b]!.compareTo(participantCounts[a]!));
    return names;
  }

  // 첫 날과 마지막 날을 포함한 총 일수
  int get days => (start == null || end == null) ? 0 : end!.difference(start!).inDays + 1;

  // 문자열을 날짜로 변환, 값이 없으면 null
  static DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v as String);
}
