// 서버에 자연어 검색을 요청하고 근거 원문을 가져오는 파일이다.
// This file sends natural language searches to the server and fetches source messages.

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/api_config.dart';
import '../../domain/models/chat_block.dart';
import '../../domain/models/search_result.dart';
import '../../domain/repositories/search_repository.dart';
import 'api_post.dart';

// 서버 연동 SearchRepository 구현
class SearchRepositoryApi implements SearchRepository {
  // 검색 작업 시작 후 완료까지 대기하여 결과 반환
  @override
  Future<SearchResult> search(String query, {String? chatroomId}) async {
    // 서버가 인덱싱된 전체 대화방을 검색하므로 chatroomId는 값만 있으면 됨
    final start = await apiPost('/run-query-async', {
      'message': query,
      'user_id': chatroomId ?? '',
      'domain': 'messenger',
      'resMethod': 'local',
    });
    final jobId = start['jobId'] as String;
    // 1.5초 간격 상태 확인, 최대 4분 후 시간 초과 발생
    for (var i = 0; i < 160; i++) {
      await Future.delayed(const Duration(milliseconds: 1500));
      final res = await http.get(Uri.parse('$apiBaseUrl/job-status/$jobId'));
      if (res.statusCode != 200) throw Exception('/job-status 요청 실패 (${res.statusCode})');
      final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final status = json['status'] as String?;
      if (status == 'done') return SearchResult.fromJson(json);
      if (status == 'error') throw Exception(json['result'] ?? '검색 중 오류가 났어요');
    }
    throw Exception('검색 시간이 너무 오래 걸려요');
  }

  // 근거가 된 대화 블록 원문 조회
  @override
  Future<ChatBlock> getChatBlock(String chatroomId, String blockId) async {
    final json = await apiPost('/messenger-body-by-ids', {'account': chatroomId, 'mail_id': blockId});
    return ChatBlock.fromJson(json as Map<String, dynamic>);
  }
}
