// 키워드 언급 횟수의 형태를 정의하는 파일이다.
// This file defines the keyword count model.

// 키워드와 언급 횟수
class KeywordCount {
  final String word;
  final int count;

  const KeywordCount({required this.word, required this.count});

  // JSON에서 키워드 횟수 생성
  factory KeywordCount.fromJson(Map<String, dynamic> json) => KeywordCount(
        word: json['word'] as String,
        count: json['count'] as int? ?? 0,
      );
}
