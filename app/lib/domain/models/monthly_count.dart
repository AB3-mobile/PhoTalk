// 월별 메시지 수의 형태를 정의하는 파일이다.
// This file defines the monthly message count model.

// 월별 메시지 수, month는 2024-03 형식
class MonthlyCount {
  final String month;
  final int count;

  const MonthlyCount({required this.month, required this.count});

  // JSON에서 월별 메시지 수 생성
  factory MonthlyCount.fromJson(Map<String, dynamic> json) => MonthlyCount(
        month: json['month'] as String,
        count: json['count'] as int? ?? 0,
      );
}
