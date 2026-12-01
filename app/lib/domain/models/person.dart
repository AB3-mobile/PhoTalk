// 대화방 참여자의 형태를 정의하는 파일이다.
// This file defines the participant model.

// 대화방 참여자 한 명
class Person {
  final String participantId;
  final String name;
  final int messageCount;
  final String? description;
  final String? shortBio;
  final String? avatarUrl;

  const Person({
    required this.participantId,
    required this.name,
    required this.messageCount,
    this.description,
    this.shortBio,
    this.avatarUrl,
  });

  // JSON에서 참여자 생성
  factory Person.fromJson(Map<String, dynamic> json) => Person(
        participantId: json['participant_id'] as String,
        name: json['name'] as String,
        messageCount: json['message_count'] as int? ?? 0,
        description: json['description'] as String?,
        shortBio: json['short_bio'] as String?,
        avatarUrl: json['avatar_url'] as String?,
      );
}
