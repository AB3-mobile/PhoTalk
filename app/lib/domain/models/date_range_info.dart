// 전체 대화의 날짜 범위 형태를 정의하는 파일이다.
// This file defines the date range model of all chats.

// 인덱싱된 전체 대화의 첫 날짜와 마지막 날짜, 데이터가 없으면 null
class DateRangeInfo {
  const DateRangeInfo({this.first, this.last});

  final DateTime? first;
  final DateTime? last;

  // JSON에서 날짜 범위 생성
  factory DateRangeInfo.fromJson(Map<String, dynamic> json) => DateRangeInfo(
        first: DateTime.tryParse((json['first_date'] ?? '').toString()),
        last: DateTime.tryParse((json['last_date'] ?? '').toString()),
      );
}
