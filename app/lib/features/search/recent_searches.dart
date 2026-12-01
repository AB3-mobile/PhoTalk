// 최근 검색어를 저장하고 관리하는 파일이다.
// This file stores and manages recent searches.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 최신순, 중복 없이 최대 10개
class RecentSearches extends ChangeNotifier {
  RecentSearches() {
    _load();
  }

  static const _key = 'recent_searches';
  static const _max = 10;

  List<String> _items = [];
  // 읽기 전용 검색어 목록
  List<String> get items => List.unmodifiable(_items);

  // 저장된 목록 읽기, 실패 시 빈 목록
  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _items = prefs.getStringList(_key) ?? [];
      notifyListeners();
    } catch (_) {}
  }

  // 기기에 저장
  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, _items);
    } catch (_) {}
  }

  // 맨 앞에 추가
  void add(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    _items = [q, ..._items.where((e) => e != q)].take(_max).toList();
    notifyListeners();
    _save();
  }

  // 검색어 삭제
  void remove(String query) {
    _items = _items.where((e) => e != query).toList();
    notifyListeners();
    _save();
  }

  // 전체 삭제
  void clear() {
    _items = [];
    notifyListeners();
    _save();
  }
}
