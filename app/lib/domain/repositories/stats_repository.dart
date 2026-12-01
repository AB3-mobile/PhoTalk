// 통계 조회 인터페이스를 정의하는 파일이다.
// This file defines the interface for statistics queries.

import '../models/keyword_count.dart';
import '../models/monthly_count.dart';

// 키워드와 메시지 수 통계 조회 인터페이스
abstract class StatsRepository {
  // 기간 안 인물별 키워드 조회
  Future<List<KeywordCount>> getKeywordsByPerson(
    String chatroomId,
    String participantId, {
    required DateTime start,
    required DateTime end,
  });

  // 월별 메시지 수 조회
  Future<List<MonthlyCount>> getMonthlyMessageCounts(
    String chatroomId,
    String participantId,
  );
}
