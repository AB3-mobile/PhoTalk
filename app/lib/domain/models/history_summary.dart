// 히스토리 화면의 대화 요약 형태를 정의하는 파일이다.
// This file defines the chat summary models of the history screen.

// 요약 기간의 주요 연락처 한 명
class HistoryContact {
  const HistoryContact({required this.name, this.description, this.shortBio});

  final String name;
  final String? description;
  final String? shortBio;

  // JSON에서 연락처 생성
  factory HistoryContact.fromJson(Map<String, dynamic> json) => HistoryContact(
        name: (json['person_name'] ?? '').toString(),
        description: json['description'] as String?,
        shortBio: json['short_bio'] as String?,
      );
}

// 월 또는 연 단위 대화 요약과 주요 연락처
class HistorySummary {
  const HistorySummary({required this.period, required this.text, required this.contacts});

  // 기간 문자열, 월별 2026-08 또는 연별 2026
  final String period;
  final String text;
  final List<HistoryContact> contacts;

  // JSON에서 요약 생성
  factory HistorySummary.fromJson(Map<String, dynamic> json) => HistorySummary(
        period: (json['summary_period'] ?? '').toString(),
        text: (json['summarized_context'] ?? '').toString(),
        contacts: (json['contacts'] as List? ?? []).map((e) => HistoryContact.fromJson(e as Map<String, dynamic>)).toList(),
      );
}
