// 서버 없이 더미 관계 데이터를 제공하는 파일이다.
// This file provides dummy relationship data without a server.

import '../../domain/models/relationship.dart';
import '../../domain/repositories/relationship_repository.dart';
import 'mock_loader.dart';

// 더미 JSON 기반 RelationshipRepository 구현
class RelationshipRepositoryMock implements RelationshipRepository {
  // 대화방의 더미 관계 목록 반환
  @override
  Future<List<Relationship>> getRelationships(
    String chatroomId, {
    required DateTime start,
    required DateTime end,
  }) async {
    final json = await loadMockJson('relationships') as Map<String, dynamic>;
    final list = json[chatroomId] as List? ?? [];
    return list
        .map((e) => Relationship.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
