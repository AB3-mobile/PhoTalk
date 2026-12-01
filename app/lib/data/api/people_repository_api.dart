// 서버에서 멤버 화면의 기간, 분위기, 통계, 대화를 가져오는 파일이다.
// This file fetches date range, mood, statistics and messages for the member screen.

import '../../domain/models/chat_block.dart';
import '../../domain/models/chatroom_mood.dart';
import '../../domain/models/daily_count.dart';
import '../../domain/models/date_range_info.dart';
import '../../domain/repositories/people_repository.dart';
import 'api_post.dart';

// 서버 연동 PeopleRepository 구현
class PeopleRepositoryApi implements PeopleRepository {
  // 전체 대화의 날짜 범위 조회
  @override
  Future<DateRangeInfo> getDateRange() async {
    final json = await apiPost('/messenger-date-range', {});
    return DateRangeInfo.fromJson((json['data'] as Map<String, dynamic>?) ?? {});
  }

  // 기간 안 대화방 분위기 조회
  @override
  Future<ChatroomMoods> getMoods(String chatroomId, {required DateTime start, required DateTime end}) async {
    final json = await apiPost('/chatroom-mood', {
      'chatroom_id': chatroomId,
      'start_date': apiDate(start),
      'end_date': apiDate(end),
    });
    return ChatroomMoods.fromJson((json['data'] as Map<String, dynamic>?) ?? {});
  }

  // 한 사람의 날짜별 메시지 수 조회
  @override
  Future<List<DailyCount>> getDailyCounts(String chatroomId, String participantId, String month) async {
    final json = await apiPost('/chatroom-person-daily-stats', {
      'chatroom_id': chatroomId,
      'participant_id': participantId,
      'month': month,
    });
    return (json['data']['days'] as List? ?? []).map((e) => DailyCount.fromJson(e as Map<String, dynamic>)).toList();
  }

  // 하루치 대화 원문 조회
  @override
  Future<List<ChatMessage>> getDayMessages(String chatroomId, String date) async {
    final json = await apiPost('/chatroom-day-messages', {'chatroom_id': chatroomId, 'date': date});
    return (json['data']['messages'] as List? ?? []).map((e) => ChatMessage.fromJson(e as Map<String, dynamic>)).toList();
  }
}
