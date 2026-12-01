// 검색 결과를 정의하고 답변을 항목으로 나누는 파일이다.
// This file defines the search result models and splits answers into items.

// 근거 대화 블록의 대화방과 위치
class SearchSource {
  final String? id;
  final String? account;

  const SearchSource({this.id, this.account});

  // 서버의 객체 형식과 예전 더미의 ID 문자열 형식 모두 지원
  factory SearchSource.fromJson(dynamic json) {
    if (json is Map) return SearchSource(id: json['id'] as String?, account: json['account'] as String?);
    return SearchSource(id: json as String?);
  }

  // 대화방과 블록 ID가 모두 있어야 원문 열람 가능
  bool get canOpen => (id ?? '').isNotEmpty && (account ?? '').isNotEmpty;
}

// 답변 안의 항목 한 개
class SearchItem {
  final String title;
  final String date;
  final String room;
  final String content;
  final SearchSource? source;

  const SearchItem({required this.title, required this.date, required this.room, required this.content, this.source});
}

// 자연어 검색의 답변과 근거
class SearchResult {
  final String answer;
  final List<SearchSource> sources;

  const SearchResult({required this.answer, required this.sources});

  // JSON에서 검색 결과 생성
  factory SearchResult.fromJson(Map<String, dynamic> json) => SearchResult(
        answer: json['result'] as String? ?? '',
        sources: (json['source_ids'] as List? ?? []).map(SearchSource.fromJson).toList(),
      );

  // 빈 답변이나 근거 없는 모름 답변은 결과 없음 처리
  bool get isEmpty {
    final a = answer.trim().toLowerCase();
    if (a.isEmpty) return true;
    if (sources.isNotEmpty) return false;
    return a.contains('unable to answer') || a.contains('i do not know') || a.contains("i don't know") || a.startsWith('i am sorry');
  }

  // 번호가 붙은 답변을 항목 목록으로 분리, 형식이 다르면 빈 목록
  List<SearchItem> get items {
    final blocks = <List<MapEntry<String, String>>>[];
    for (final raw in answer.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      final head = RegExp(r'^\d+\.\s*([^:]+):\s*(.*)$').firstMatch(line);
      if (head != null) {
        blocks.add([MapEntry(head.group(1)!.trim(), head.group(2)!.trim())]);
        continue;
      }
      if (blocks.isEmpty) continue;
      final field = RegExp(r'^([^:]{1,10}):\s*(.*)$').firstMatch(line);
      if (field != null) {
        blocks.last.add(MapEntry(field.group(1)!.trim(), field.group(2)!.trim()));
      } else {
        // 이어지는 줄은 앞 필드 값에 연결
        final last = blocks.last.removeLast();
        blocks.last.add(MapEntry(last.key, '${last.value}\n$line'));
      }
    }
    // 필드 목록에서 key에 해당하는 값 추출
    String pick(List<MapEntry<String, String>> f, String key) =>
        f.firstWhere((e) => e.key == key, orElse: () => const MapEntry('', '')).value;
    final out = <SearchItem>[];
    for (var i = 0; i < blocks.length; i++) {
      final f = blocks[i];
      // 항목과 근거의 순서가 같다고 보고 같은 번호끼리 연결
      final src = sources.length == blocks.length ? sources[i] : null;
      final other = f.where((e) => e.key != '날짜' && e.key != '내용').toList();
      out.add(SearchItem(
        title: f.first.value,
        date: pick(f, '날짜'),
        room: other.length > 1 ? other[1].value : '',
        content: pick(f, '내용'),
        source: src,
      ));
    }
    return out;
  }
}
