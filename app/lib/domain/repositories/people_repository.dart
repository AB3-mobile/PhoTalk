// 멤버 화면 데이터 조회 인터페이스를 정의하는 파일이다.
// This file defines the interface for member screen data queries.

import '../models/chat_block.dart';
import '../models/chatroom_mood.dart';
import '../models/daily_count.dart';
import '../models/date_range_info.dart';

// 기간, 분위기, 통계, 대화 조회 인터페이스
abstract class PeopleRepository {
  // 전체 대화방의 첫 날짜와 마지막 날짜 조회
  Future<DateRangeInfo> getDateRange();

  // 기간 안 월별, 연별 분위기 조회
  Future<ChatroomMoods> getMoods(String chatroomId, {required DateTime start, required DateTime end});

  // 한 사람의 날짜별 메시지 수 조회, 날짜 오름차순
  Future<List<DailyCount>> getDailyCounts(String chatroomId, String participantId, String month);

  // 하루치 원문 대화 조회, 시간 오름차순
  Future<List<ChatMessage>> getDayMessages(String chatroomId, String date);
}
