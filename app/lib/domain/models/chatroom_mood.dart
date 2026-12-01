// 대화방 분위기 데이터의 형태를 정의하는 파일이다.
// This file defines the mood models of a chatroom.

// 분위기 한 건, period는 월별 2026-08 또는 연별 2026 형식
class ChatroomMood {
  const ChatroomMood({required this.period, required this.description, this.score});

  final String period;
  final String description;
  final double? score;

  // 서버의 월별 또는 연별 항목에서 생성
  factory ChatroomMood.fromJson(Map<String, dynamic> json) => ChatroomMood(
        period: (json['period'] ?? '').toString(),
        description: (json['mood_description'] ?? '').toString(),
        score: (json['mood_score'] as num?)?.toDouble(),
      );
}

// 기간 안의 월별, 연별 분위기 모음
class ChatroomMoods {
  const ChatroomMoods({this.monthly = const [], this.yearly = const []});

  final List<ChatroomMood> monthly;
  final List<ChatroomMood> yearly;

  // JSON에서 분위기 모음 생성
  factory ChatroomMoods.fromJson(Map<String, dynamic> json) => ChatroomMoods(
        monthly: (json['monthly'] as List? ?? []).map((e) => ChatroomMood.fromJson(e as Map<String, dynamic>)).toList(),
        yearly: (json['yearly'] as List? ?? []).map((e) => ChatroomMood.fromJson(e as Map<String, dynamic>)).toList(),
      );

  // 화면에 보여줄 대표 분위기 선택, 없으면 null
  // 끝 연도의 연별, 가장 늦은 연별, 가장 늦은 월별 순서
  ChatroomMood? representative(DateTime end) {
    final withText = yearly.where((m) => m.description.isNotEmpty).toList();
    for (final m in withText) {
      if (m.period == '${end.year}') return m;
    }
    if (withText.isNotEmpty) return withText.last;
    final months = monthly.where((m) => m.description.isNotEmpty).toList();
    return months.isEmpty ? null : months.last;
  }

  // 대화가 있었던 가장 늦은 달, 최근 대화순 정렬에 사용
  String? get lastMonth => monthly.isEmpty ? null : monthly.map((m) => m.period).reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
}
