// 데이터 수집 화면들이 함께 쓰는 상태를 관리하는 파일이다.
// This file manages the state shared by the data collection screens.

import 'package:flutter/material.dart';

import '../../domain/models/chat_preview.dart';
import '../../domain/models/person.dart';
import '../../domain/models/photo_match.dart';
import '../../domain/repositories/photo_repository.dart';
import 'collect_data.dart';

// 이름 입력 전 사진 선택 상태
typedef SelectionSnapshot = ({List<int> selected, Map<int, String> names, Set<int> touched, int uploaded});

// 수집 화면 공용 상태
class CollectController extends ChangeNotifier {
  final List<PickedPhoto> photos = [];
  int uploadedPhotoCount = 0;

  // 그래프 만들기 전까지 서버에 올리지 않은 대화방
  final List<PickedChat> pendingChats = [];
  int uploadedCount = 0;
  final List<String> graphJobIds = [];
  final List<String> roomIds = [];
  final List<int> selectedPhotos = [];
  final Map<int, String> photoNames = {};
  final List<Person> knownPeople = [];
  final Map<int, PhotoMatch> photoMatches = {};
  final Set<int> matchingPhotos = {};
  final Set<int> matchFailedPhotos = {};
  // 직접 저장한 사진, 자동 채움의 덮어쓰기 방지
  final Set<int> _nameTouched = {};

  // 아는 사람이 있을 때만 얼굴 자동 매칭
  bool get autoMatchEnabled => knownPeople.isNotEmpty;

  // 매칭 후보는 선택한 대화방 참여자
  List<String> get candidateNames => knownPeople.map((p) => p.name).toList();

  // 매칭 안 한 사진을 차례로 서버에 전송
  // 이름이 비어 있으면 가장 큰 얼굴의 이름 채움
  Future<void> autoMatch(PhotoRepository repo) async {
    if (!autoMatchEnabled) return;
    final candidates = candidateNames;
    for (final id in List.of(selectedPhotos)) {
      if (photoMatches.containsKey(id) || matchingPhotos.contains(id)) continue;
      matchingPhotos.add(id);
      matchFailedPhotos.remove(id);
      notifyListeners();
      try {
        final photo = photos[id];
        final match = await repo.matchPhoto(bytes: photo.bytes, fileName: photo.name, candidates: candidates);
        photoMatches[id] = match;
        final name = match.bestName;
        // 도중에 선택이 바뀌면 채우지 않음
        if (name != null && selectedPhotos.contains(id) && !_nameTouched.contains(id) && !photoNames.containsKey(id)) {
          photoNames[id] = name;
        }
      } catch (_) {
        matchFailedPhotos.add(id);
      } finally {
        matchingPhotos.remove(id);
        notifyListeners();
      }
    }
  }

  // 이름 후보 인물 설정
  void setKnownPeople(List<Person> people) {
    knownPeople
      ..clear()
      ..addAll(people);
    notifyListeners();
  }

  // 대화방 추가, 업로드는 그래프 만들기 때 실행
  void addPending(PickedChat chat) {
    pendingChats.add(chat);
    notifyListeners();
  }

  // 대화방 교체
  void replacePending(int index, PickedChat chat) {
    pendingChats[index] = chat;
    notifyListeners();
  }

  // 대화방 삭제
  void removePending(int index) {
    pendingChats.removeAt(index);
    notifyListeners();
  }

  // 업로드 결과 기록
  void markUploaded({String? graphJobId, String? roomId}) {
    uploadedCount++;
    if (graphJobId != null && !graphJobIds.contains(graphJobId)) graphJobIds.add(graphJobId);
    if (roomId != null && !roomIds.contains(roomId)) roomIds.add(roomId);
    notifyListeners();
  }

  // 사진 추가 후 새 사진 번호 반환
  List<int> addPhotos(List<PickedPhoto> picked) {
    final start = photos.length;
    photos.addAll(picked);
    notifyListeners();
    return List.generate(picked.length, (i) => start + i);
  }

  // 선택 변경 반영, 사진 업로드는 처음부터 다시 진행
  void setSelection(List<int> ids) {
    selectedPhotos
      ..clear()
      ..addAll(ids);
    photoNames.removeWhere((id, _) => !ids.contains(id));
    // 빠진 사진의 매칭 결과 정리
    photoMatches.removeWhere((id, _) => !ids.contains(id));
    matchFailedPhotos.removeWhere((id) => !ids.contains(id));
    _nameTouched.removeWhere((id) => !ids.contains(id));
    uploadedPhotoCount = 0;
    notifyListeners();
  }

  // 현재 선택 상태 보관
  SelectionSnapshot snapshotSelection() => (
        selected: List.of(selectedPhotos),
        names: Map.of(photoNames),
        touched: Set.of(_nameTouched),
        uploaded: uploadedPhotoCount,
      );

  // 보관한 선택 상태로 복원, 이름 입력을 끝내지 않았을 때 사용
  void restoreSelection(SelectionSnapshot s) {
    selectedPhotos
      ..clear()
      ..addAll(s.selected);
    photoNames
      ..clear()
      ..addAll(s.names);
    _nameTouched
      ..clear()
      ..addAll(s.touched);
    uploadedPhotoCount = s.uploaded;
    notifyListeners();
  }

  // 선택 순서 기준 사진 선택 취소
  void deselectAt(int index) {
    if (index < 0 || index >= selectedPhotos.length) return;
    setSelection(List.of(selectedPhotos)..removeAt(index));
  }

  // 사진 업로드 기록
  void markPhotoUploaded() {
    uploadedPhotoCount++;
    notifyListeners();
  }

  // 선택 순서대로 사진 목록 반환
  List<PickedPhoto> get selectedPhotoFiles => selectedPhotos.map((id) => photos[id]).toList();

  // 사진의 인물 이름 저장, 비면 삭제
  void setName(int photo, String name) {
    _nameTouched.add(photo);
    final n = name.trim();
    if (n.isEmpty) {
      photoNames.remove(photo);
    } else {
      photoNames[photo] = n;
    }
    notifyListeners();
  }

  // 선택한 사진 수
  int get photoCount => selectedPhotos.length;
  // 이름 입력한 사진 수
  int get namedCount => photoNames.length;

  // 대화방 미리보기 목록
  List<ChatPreview> get previews => pendingChats.map((c) => c.preview).toList();

  // 중복 없는 참여자 이름 목록
  List<String> get participantNames {
    final names = <String>{};
    for (final p in previews) {
      names.addAll(p.participants);
    }
    names.addAll(knownPeople.map((p) => p.name));
    return names.toList();
  }

  // 참여자별 메시지 수
  Map<String, int> get messageCounts {
    final map = <String, int>{};
    for (final p in previews) {
      p.participantCounts.forEach((k, v) => map[k] = (map[k] ?? 0) + v);
    }
    for (final p in knownPeople) {
      map[p.name] = (map[p.name] ?? 0) + p.messageCount;
    }
    return map;
  }

  // 전체 메시지 수
  int get messageTotal => previews.fold(0, (sum, p) => sum + p.messageCount);

  // 전체 참여자 수
  int get participantTotal => participantNames.length;

  // 가장 이른 날짜와 늦은 날짜, 없으면 null
  DateTimeRange? get period {
    DateTime? s;
    DateTime? e;
    for (final p in previews) {
      if (p.start != null && (s == null || p.start!.isBefore(s))) s = p.start;
      if (p.end != null && (e == null || p.end!.isAfter(e))) e = p.end;
    }
    return (s == null || e == null) ? null : DateTimeRange(start: s, end: e);
  }
}
