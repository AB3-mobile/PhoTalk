// 대화방 조회와 업로드 기능의 인터페이스를 정의하는 파일이다.
// This file defines the interface for chatroom queries and uploads.

import '../models/chat_preview.dart';
import '../models/chatroom.dart';
import '../models/graph_build_status.dart';
import '../models/person.dart';
import '../models/upload_status.dart';

// 대화방과 참여자 조회 인터페이스
abstract class ChatroomRepository {
  // 대화방 목록 조회
  Future<List<Chatroom>> getChatrooms();

  // 참여자 목록 조회
  Future<List<Person>> getPeople(String chatroomId);

  // 기간 안 메시지 수가 담긴 참여자 조회, participantId가 있으면 한 명만
  Future<List<Person>> getPersonDetail(
    String chatroomId, {
    required DateTime start,
    required DateTime end,
    String? participantId,
  });

  // 카카오톡 내보내기 텍스트 업로드 후 jobId 반환
  Future<String> uploadMessenger(
      {required String content, String? filename, String? roomName});

  // 업로드 작업 상태 조회
  Future<UploadStatus> getUploadStatus(String jobId);

  // 업로드 전 미리보기 조회
  Future<ChatPreview> previewMessenger({
    required String content,
    required String fileName,
    required int sizeBytes,
  });

  // 그래프 구축 진행률 조회
  Future<GraphBuildStatus> getGraphBuildStatus(String jobId);
}
