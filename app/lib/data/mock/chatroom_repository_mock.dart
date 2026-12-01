// 서버 없이 더미 데이터로 대화방 기능을 흉내 내는 파일이다.
// This file simulates chatroom features with dummy data without a server.

import '../../domain/models/chat_preview.dart';
import '../../domain/models/chatroom.dart';
import '../../domain/models/graph_build_status.dart';
import '../../domain/models/person.dart';
import '../../domain/models/upload_status.dart';
import '../../domain/repositories/chatroom_repository.dart';
import 'mock_loader.dart';

// 더미 JSON 기반 ChatroomRepository 구현
class ChatroomRepositoryMock implements ChatroomRepository {
  // 더미 대화방 목록 반환
  @override
  Future<List<Chatroom>> getChatrooms() async {
    final json = await loadMockJson('chatrooms') as Map<String, dynamic>;
    final rooms = json['data']['chatrooms'] as List;
    return rooms
        .map((e) => Chatroom.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // 더미 참여자 목록 반환
  @override
  Future<List<Person>> getPeople(String chatroomId) async {
    final json = await loadMockJson('people') as Map<String, dynamic>;
    final people = json[chatroomId] as List? ?? [];
    return people
        .map((e) => Person.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // 더미 참여자 정보 반환, ID가 있으면 한 명만 선택
  @override
  Future<List<Person>> getPersonDetail(
    String chatroomId, {
    required DateTime start,
    required DateTime end,
    String? participantId,
  }) async {
    final people = await getPeople(chatroomId);
    if (participantId == null) return people;
    return people.where((p) => p.participantId == participantId).toList();
  }

  // 업로드 성공 흉내
  @override
  Future<String> uploadMessenger(
          {required String content, String? filename, String? roomName}) async =>
      'mock';

  // 업로드 즉시 완료 상태 반환
  @override
  Future<UploadStatus> getUploadStatus(String jobId) async =>
      const UploadStatus(status: 'done', message: '완료');

  // 고정 샘플 미리보기 반환
  @override
  Future<ChatPreview> previewMessenger({
    required String content,
    required String fileName,
    required int sizeBytes,
  }) async {
    return ChatPreview(
      fileName: fileName,
      sizeBytes: sizeBytes,
      content: content,
      suggestedName: '스터디 모임',
      participantCounts: {'지민': 400, '서연': 300, '민수': 200, '하은': 150, '도윤': 134, '유진': 100},
      start: DateTime(2026, 9, 7),
      end: DateTime(2026, 9, 30),
      messageCount: 1284,
    );
  }

  int _tick = 0;

  // 호출할 때마다 진행률이 오르는 동작 흉내
  @override
  Future<GraphBuildStatus> getGraphBuildStatus(String jobId) async {
    _tick++;
    final p = (_tick * 12).clamp(0, 100);
    return GraphBuildStatus(status: p >= 100 ? 'done' : 'running', progress: p, message: '진행 중');
  }
}
