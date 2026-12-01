// 검색 한 번의 진행 상태를 관리하는 파일이다.
// This file manages the state of a search.

import 'package:flutter/foundation.dart';

import '../../domain/models/search_result.dart';
import '../../domain/repositories/chatroom_repository.dart';
import '../../domain/repositories/search_repository.dart';

// 검색 진행 상태
enum SearchPhase { idle, loading, done, empty, error }

// 검색 상태 관리
class SearchSession extends ChangeNotifier {
  SearchSession(this._search, this._rooms);

  final SearchRepository _search;
  final ChatroomRepository _rooms;

  SearchPhase phase = SearchPhase.idle;
  String query = '';
  SearchResult? result;
  String? error;
  // 이전 검색의 늦은 답을 버리는 번호
  int _ticket = 0;

  // 전체 대화방 검색
  Future<void> run(String text) async {
    final q = text.trim();
    if (q.isEmpty) return;
    final ticket = ++_ticket;
    query = q;
    phase = SearchPhase.loading;
    result = null;
    error = null;
    notifyListeners();
    try {
      final rooms = (await _rooms.getChatrooms()).where((r) => r.indexed).toList();
      if (rooms.isEmpty) throw Exception('그래프가 만들어진 대화방이 없어요');
      final r = await _search.search(q, chatroomId: rooms.first.id);
      if (ticket != _ticket) return;
      result = r;
      phase = r.isEmpty ? SearchPhase.empty : SearchPhase.done;
    } catch (e) {
      if (ticket != _ticket) return;
      error = e.toString().replaceFirst('Exception: ', '');
      phase = SearchPhase.error;
    }
    notifyListeners();
  }

  // 검색 취소
  void cancel() {
    _ticket++;
    phase = SearchPhase.idle;
    notifyListeners();
  }

  // 결과 초기화
  void reset() => cancel();
}
