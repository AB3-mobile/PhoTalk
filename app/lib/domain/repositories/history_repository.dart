// 히스토리 데이터 조회 인터페이스를 정의하는 파일이다.
// This file defines the interface for history data queries.

import '../models/history_summary.dart';
import '../models/keyword_count.dart';
import '../models/keyword_mentioner.dart';

// 월별 요약과 키워드 조회 인터페이스
abstract class HistoryRepository {
  // 월별 요약 조회, 기간 오름차순
  Future<List<HistorySummary>> getMonthlySummaries(String chatroomId);

  // 월별 키워드 순위 조회, 언급 많은 순
  Future<Map<String, List<KeywordCount>>> getMonthlyKeywords(String chatroomId);

  // 한 달의 날짜별 키워드 횟수 조회, month는 2026-08 형식
  Future<Map<String, List<KeywordCount>>> getDailyKeywords(String chatroomId, String month);

  // 특정 날짜의 키워드 언급자 조회, 많은 순
  Future<List<KeywordMentioner>> getKeywordMentioners(String chatroomId, String date, String keyword);
}
