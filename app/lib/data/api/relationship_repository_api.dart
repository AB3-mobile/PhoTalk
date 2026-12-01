// 서버에서 참여자 사이 관계를 가져오는 파일이다.
// This file fetches relationships between participants from the server.

import '../../domain/models/relationship.dart';
import '../../domain/repositories/relationship_repository.dart';
import 'api_post.dart';

// 서버 연동 RelationshipRepository 구현
class RelationshipRepositoryApi implements RelationshipRepository {
  // 기간 안 참여자 관계 조회
  @override
  Future<List<Relationship>> getRelationships(
    String chatroomId, {
    required DateTime start,
    required DateTime end,
  }) async {
    final json = await apiPost('/chatroom-relationships', {
      'chatroom_id': chatroomId,
      'start_date': apiDate(start),
      'end_date': apiDate(end),
    });
    return (json['data']['relationships'] as List).map((e) => Relationship.fromJson(e as Map<String, dynamic>)).toList();
  }
}
