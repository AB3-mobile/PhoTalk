// 키워드 언급자의 형태를 정의하는 파일이다.
// This file defines the keyword mentioner model.

// 특정 날짜에 키워드를 언급한 사람과 횟수
class KeywordMentioner {
  const KeywordMentioner({required this.name, required this.count});

  final String name;
  final int count;

  // JSON에서 언급자 생성
  factory KeywordMentioner.fromJson(Map<String, dynamic> json) => KeywordMentioner(
        name: (json['name'] ?? json['participant_id'] ?? '').toString(),
        count: (json['count'] as num?)?.toInt() ?? 0,
      );
}
