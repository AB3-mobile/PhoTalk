// 서버 없이 더미 검색 결과를 제공하는 파일이다.
// This file provides dummy search results without a server.

import '../../domain/models/chat_block.dart';
import '../../domain/models/search_result.dart';
import '../../domain/repositories/search_repository.dart';
import 'mock_loader.dart';

// 더미 JSON 기반 SearchRepository 구현
class SearchRepositoryMock implements SearchRepository {
  // 질문과 무관하게 같은 답 반환
  @override
  Future<SearchResult> search(String query, {String? chatroomId}) async {
    final json = await loadMockJson('search') as Map<String, dynamic>;
    return SearchResult.fromJson(json);
  }

  // 더미 대화 블록 반환, 없으면 오류 발생
  @override
  Future<ChatBlock> getChatBlock(String chatroomId, String blockId) async {
    final json = await loadMockJson('chat_blocks') as Map<String, dynamic>;
    final block = json[blockId] as Map<String, dynamic>?;
    if (block == null) {
      throw StateError('대화를 찾을 수 없습니다: $blockId');
    }
    return ChatBlock.fromJson(block);
  }
}
