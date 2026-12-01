// 서버에서 대화방과 참여자 정보를 가져오고 대화를 업로드하는 파일이다.
// This file fetches chatroom and participant data and uploads chats through the server.

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/api_config.dart';
import '../../domain/models/chat_preview.dart';
import '../../domain/models/chatroom.dart';
import '../../domain/models/graph_build_status.dart';
import '../../domain/models/person.dart';
import '../../domain/models/upload_status.dart';
import '../../domain/repositories/chatroom_repository.dart';
import 'api_post.dart' show apiDate;

// 서버 연동 ChatroomRepository 구현
class ChatroomRepositoryApi implements ChatroomRepository {
  // POST 요청 후 응답 JSON 반환, 실패 시 예외 발생
  Future<dynamic> _post(String path, Map<String, dynamic> body) async {
    final res = await http.post(
      Uri.parse('$apiBaseUrl$path'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (res.statusCode != 200) {
      throw Exception('$path 요청 실패 (${res.statusCode})');
    }
    return jsonDecode(utf8.decode(res.bodyBytes)); // 한글 깨짐 방지
  }

  // 메신저 대화방 목록 조회
  @override
  Future<List<Chatroom>> getChatrooms() async {
    final json = await _post('/messenger-chatrooms', {});
    return (json['data']['chatrooms'] as List)
        .map((e) => Chatroom.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // 대화방 참여자 목록 조회
  @override
  Future<List<Person>> getPeople(String chatroomId) async {
    final json = await _post('/chatroom-people', {'chatroom_id': chatroomId});
    return (json['data']['people'] as List)
        .map((e) => Person.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // 기간 안 메시지 수가 담긴 참여자 정보 조회
  @override
  Future<List<Person>> getPersonDetail(
    String chatroomId, {
    required DateTime start,
    required DateTime end,
    String? participantId,
  }) async {
    final json = await _post('/chatroom-person-detail', {
      'chatroom_id': chatroomId,
      'participant_id': participantId ?? '',
      'start_date': apiDate(start),
      'end_date': apiDate(end),
    });
    return (json['data']['people'] as List)
        .map((e) => Person.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // 대화 텍스트 업로드 후 jobId 반환
  @override
  Future<String> uploadMessenger(
      {required String content, String? filename, String? roomName}) async {
    final json = await _post('/message-upload', {
      'content': content,
      'room_name': roomName ?? '', // 비우면 서버가 대화 내용과 파일명으로 방 이름 추측
      'filename': filename ?? '',
    });
    return json['jobId'] as String;
  }

  // 업로드 작업 진행 상태 조회
  @override
  Future<UploadStatus> getUploadStatus(String jobId) async {
    final res = await http.get(Uri.parse('$apiBaseUrl/message-upload-status/$jobId'));
    return UploadStatus.fromJson(
        jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
  }

  // 대화 파일을 보내 업로드 전 미리보기 조회
  @override
  Future<ChatPreview> previewMessenger({
    required String content,
    required String fileName,
    required int sizeBytes,
  }) async {
    final json = await _post('/message-preview', {
      'content': content,
      'filename': fileName,
    });
    return ChatPreview.fromJson(
      json['data'] as Map<String, dynamic>,
      fileName: fileName,
      sizeBytes: sizeBytes,
      content: content,
    );
  }

  // 최근 작업 목록에서 jobId에 맞는 진행률 조회
  @override
  Future<GraphBuildStatus> getGraphBuildStatus(String jobId) async {
    final res = await http.get(Uri.parse('$apiBaseUrl/indexing-history'));
    if (res.statusCode != 200) throw Exception('진행률 조회 실패 (${res.statusCode})');
    final list = (jsonDecode(utf8.decode(res.bodyBytes)) as List).cast<Map<String, dynamic>>();
    final job = list.where((e) => e['job_id'] == jobId).firstOrNull;
    if (job == null) return const GraphBuildStatus(status: 'unknown', progress: 0, message: '');
    return GraphBuildStatus.fromJson(job);
  }
}
