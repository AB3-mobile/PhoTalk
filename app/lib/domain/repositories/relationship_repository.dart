// 참여자 관계 조회 인터페이스를 정의하는 파일이다.
// This file defines the interface for relationship queries.

import '../models/relationship.dart';

// 참여자 관계 조회 인터페이스
abstract class RelationshipRepository {
  // 기간 안 관계 목록 조회
  Future<List<Relationship>> getRelationships(
    String chatroomId, {
    required DateTime start,
    required DateTime end,
  });
}
