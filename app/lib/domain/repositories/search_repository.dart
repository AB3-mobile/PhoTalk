// 검색 기능 인터페이스를 정의하는 파일이다.
// This file defines the interface for search.

import '../models/chat_block.dart';
import '../models/search_result.dart';

// 자연어 검색과 근거 원문 조회 인터페이스
abstract class SearchRepository {
  // 자연어 검색 실행
  Future<SearchResult> search(String query, {String? chatroomId});

  // 근거 대화 블록 조회
  Future<ChatBlock> getChatBlock(String chatroomId, String blockId);
}
