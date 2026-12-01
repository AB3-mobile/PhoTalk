// 참여자 사이 관계의 형태를 정의하는 파일이다.
// This file defines the relationship model between participants.

// 이름 기준의 두 참여자 관계
class Relationship {
  final String source;
  final String target;
  final String relationLabel;
  final String? description;

  const Relationship({
    required this.source,
    required this.target,
    required this.relationLabel,
    this.description,
  });

  // JSON에서 관계 생성
  factory Relationship.fromJson(Map<String, dynamic> json) => Relationship(
        source: json['source'] as String,
        target: json['target'] as String,
        relationLabel: json['relation_label'] as String,
        description: json['description'] as String?,
      );
}
