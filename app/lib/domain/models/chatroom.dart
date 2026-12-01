// 대화방 요약 정보의 형태를 정의하는 파일이다.
// This file defines the summary model of a chatroom.

// 대화방 한 개의 요약 정보
class Chatroom {
  final String id;
  final String name;
  final int messageCount;
  final int participantCount;
  final List<String> topParticipants;
  final bool indexed;

  const Chatroom({
    required this.id,
    required this.name,
    required this.messageCount,
    required this.participantCount,
    required this.topParticipants,
    required this.indexed,
  });

  // JSON에서 대화방 생성
  factory Chatroom.fromJson(Map<String, dynamic> json) => Chatroom(
        id: json['chatroom_id'] as String,
        name: json['chatroom_name'] as String,
        messageCount: json['message_count'] as int? ?? 0,
        participantCount: json['participant_count'] as int? ?? 0,
        topParticipants:
            (json['top_participants'] as List? ?? []).cast<String>(),
        indexed: json['indexed'] as bool? ?? false,
      );
}
