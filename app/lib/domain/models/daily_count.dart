// 하루 메시지 수의 형태를 정의하는 파일이다.
// This file defines the daily message count model.

// 하루의 메시지 수, date는 2022-05-19 형식
class DailyCount {
  const DailyCount({required this.date, required this.count});

  final String date;
  final int count;

  // JSON에서 날짜별 메시지 수 생성
  factory DailyCount.fromJson(Map<String, dynamic> json) => DailyCount(
        date: (json['date'] ?? '').toString(),
        count: (json['count'] as num?)?.toInt() ?? 0,
      );
}
