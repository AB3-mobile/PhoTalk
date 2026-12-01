// 멤버 화면에서 쓰는 숫자, 날짜, 시간 형식을 만드는 파일이다.
// This file formats numbers, dates and times for the member screen.

// 멤버 화면에서 쓰는 숫자·날짜·시간 글자 만들기

// 두 자리 문자열 변환
String _two(int n) => n.toString().padLeft(2, '0');

// 천 단위 쉼표 추가
String formatNumber(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

// 건수 표시
String formatCount(int n) => '${formatNumber(n)}건';

// 2022.03.01 형식
String formatDot(DateTime d) => '${d.year}.${_two(d.month)}.${_two(d.day)}';

// 2022-05-19 형식, 날짜 비교용
String isoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

// 2022.03 형식
String formatYm(DateTime d) => '${d.year}.${_two(d.month)}';

// 서버가 쓰는 2022-05 월 형식
String monthKey(int year, int month) => '$year-${_two(month)}';

// 24시간 표기를 오전과 오후 표기로 변환
String formatClock(String hhmm) {
  final p = hhmm.split(':');
  if (p.length < 2) return hhmm;
  final h = int.tryParse(p[0]);
  if (h == null) return hhmm;
  final ampm = h < 12 ? '오전' : '오후';
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$ampm $h12:${p[1]}';
}
