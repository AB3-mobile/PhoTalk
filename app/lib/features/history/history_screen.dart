// 월별 요약, 연락처, 키워드를 보여 주는 히스토리 화면을 담당하는 파일이다.
// This file handles the history screen with monthly summaries, contacts and keywords.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_colors.dart';
import '../../core/app_text.dart';
import '../../domain/models/chatroom.dart';
import '../../domain/models/history_summary.dart';
import '../../domain/models/keyword_count.dart';
import '../../domain/models/keyword_mentioner.dart';
import '../../domain/repositories/chatroom_repository.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/repositories/photo_repository.dart';
import '../collect/widgets/circle_icon_button.dart';
import '../collect/widgets/person_avatar.dart';
import '../menu/app_menu_drawer.dart';
import '../search/search_panel.dart';

// 히스토리 화면
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  // 상태 객체 생성
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Chatroom> _rooms = [];
  String? _roomId;
  Map<String, HistorySummary> _summaries = {};
  Map<String, List<KeywordCount>> _keywords = {};
  List<String> _periods = [];
  int? _year;
  int? _month;
  bool _loading = true;
  String? _error;
  String? _detail;
  final Map<String, Map<String, List<KeywordCount>>> _dailyCache = {};
  bool _dailyLoading = false;
  bool _dailyFailed = false;
  int? _selDay;
  final Map<String, List<KeywordMentioner>> _mentionCache = {};
  bool _mentionFailed = false;
  // 늦게 온 응답을 버리기 위한 번호
  int _token = 0;
  final Map<String, Uint8List> _faces = {};
  _Drop? _drop;
  double _pillsTop = 0;
  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _pillsKey = GlobalKey();

  // 초기값 설정
  @override
  void initState() {
    super.initState();
    _init();
  }

  // 첫 대화방의 히스토리 불러오기
  Future<void> _init() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _rooms = await context.read<ChatroomRepository>().getChatrooms();
    } catch (_) {}
    if (!mounted) return;
    final indexed = _rooms.where((r) => r.indexed).toList();
    final id = indexed.firstOrNull?.id ?? _rooms.firstOrNull?.id;
    if (id == null) {
      setState(() {
        _loading = false;
        _error = '표시할 대화방이 없어요. 서버가 켜져 있는지 확인해 주세요.';
      });
      return;
    }
    await _load(id);
  }

  // 월별 요약과 키워드 조회 후 최근 달 선택
  Future<void> _load(String roomId) async {
    final repo = context.read<HistoryRepository>();
    final token = ++_token;
    setState(() {
      _roomId = roomId;
      _loading = true;
      _error = null;
      _detail = null;
      _selDay = null;
      _dailyCache.clear();
      _mentionCache.clear();
      _faces.clear();
    });
    try {
      final results = await Future.wait([repo.getMonthlySummaries(roomId), repo.getMonthlyKeywords(roomId)]);
      if (!mounted || token != _token) return;
      final summaries = {for (final s in results[0] as List<HistorySummary>) s.period: s};
      final keywords = results[1] as Map<String, List<KeywordCount>>;
      final periods = {...summaries.keys, ...keywords.keys}.toList()..sort();
      setState(() {
        _summaries = summaries;
        _keywords = keywords;
        _periods = periods;
        _loading = false;
        if (periods.isNotEmpty) _select(periods.last);
      });
      _loadFaces(summaries.values.expand((s) => s.contacts.map((c) => c.name)).toSet());
    } catch (_) {
      if (!mounted || token != _token) return;
      setState(() {
        _loading = false;
        _error = '히스토리를 불러오지 못했어요. 서버 연결을 확인해 주세요.';
      });
    }
  }

  // 연락처 얼굴 사진 조회, 실패 시 기본 아바타
  Future<void> _loadFaces(Set<String> names) async {
    final repo = context.read<PhotoRepository>();
    await Future.wait(names.map((name) async {
      try {
        final bytes = await repo.getPersonFace(name, random: true);
        if (bytes != null && mounted) setState(() => _faces[name] = bytes);
      } catch (_) {}
    }));
  }

  // 기간 문자열로 연도와 월 설정
  void _select(String period) {
    final p = period.split('-');
    _year = int.parse(p[0]);
    _month = int.parse(p[1]);
  }

  // 선택한 기간 문자열
  String get _key => '$_year-${_month.toString().padLeft(2, '0')}';
  // 데이터가 있는 연도
  List<int> get _years => {for (final p in _periods) int.parse(p.split('-')[0])}.toList();
  // 선택 연도의 데이터가 있는 월
  List<int> get _months => [for (final p in _periods) if (p.startsWith('$_year-')) int.parse(p.split('-')[1])];

  // 연도 변경 시 가장 최근 달 선택
  void _pickYear(int y) {
    setState(() {
      _year = y;
      _month = _months.last;
      _detail = null;
      _selDay = null;
    });
  }

  // 키워드의 일별 언급 상세 열기
  Future<void> _openDetail(String word) async {
    final month = _key;
    final roomId = _roomId!;
    setState(() {
      _detail = word;
      _selDay = null;
      _dailyFailed = false;
      _dailyLoading = !_dailyCache.containsKey(month);
    });
    if (!_dailyLoading) return;
    try {
      final daily = await context.read<HistoryRepository>().getDailyKeywords(roomId, month);
      if (!mounted) return;
      setState(() {
        _dailyCache[month] = daily;
        _dailyLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _dailyLoading = false;
          _dailyFailed = true;
        });
      }
    }
  }

  // 언급자 캐시 키
  String _mentionKey(int day) => '$_detail|$_key-${day.toString().padLeft(2, '0')}';

  // 막대 선택 시 언급자 조회, 다시 누르면 해제
  Future<void> _selectBar(int day) async {
    if (_selDay == day) {
      setState(() => _selDay = null);
      return;
    }
    final key = _mentionKey(day);
    final date = '$_key-${day.toString().padLeft(2, '0')}';
    final word = _detail!;
    final roomId = _roomId!;
    setState(() {
      _selDay = day;
      _mentionFailed = false;
    });
    if (_mentionCache.containsKey(key)) return;
    try {
      final list = await context.read<HistoryRepository>().getKeywordMentioners(roomId, date, word);
      if (!mounted) return;
      setState(() => _mentionCache[key] = list);
    } catch (_) {
      if (mounted && _selDay == day) setState(() => _mentionFailed = true);
    }
  }

  // 선택한 달의 언급 날짜와 횟수
  List<(int, int)> _daysOf(String word) {
    final daily = _dailyCache[_key] ?? const <String, List<KeywordCount>>{};
    final dates = daily.keys.toList()..sort();
    final result = <(int, int)>[];
    for (final d in dates) {
      for (final k in daily[d]!) {
        if (k.word == word) result.add((int.parse(d.substring(8, 10)), k.count));
      }
    }
    return result;
  }

  // 대화방 선택 목록 표시
  Future<void> _pickRoom() async {
    final indexed = _rooms.where((r) => r.indexed).toList();
    final list = indexed.isNotEmpty ? indexed : _rooms;
    if (list.isEmpty) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            for (final r in list)
              ListTile(
                title: Text(r.name, style: appText(15, weight: FontWeight.w600)),
                subtitle: Text('참여자 ${r.participantCount}명', style: appText(12, color: AppColors.textSecondary)),
                trailing: r.id == _roomId ? const Icon(Icons.check_rounded, color: AppColors.accent) : null,
                onTap: () => Navigator.pop(context, r.id),
              ),
          ],
        ),
      ),
    );
    if (picked != null && picked != _roomId) _load(picked);
  }

  // 현재 대화방 이름
  String _roomName() {
    for (final r in _rooms) {
      if (r.id == _roomId) return r.name;
    }
    return '대화방';
  }

  // 연도와 월 선택 표시 여부
  bool get _showPills => !_loading && _error == null && _periods.isNotEmpty;

  // 드롭다운 열기와 닫기
  void _openDrop(_Drop d) {
    if (_drop == d) {
      setState(() => _drop = null);
      return;
    }
    final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final pillsBox = _pillsKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox != null && pillsBox != null) {
      _pillsTop = pillsBox.localToGlobal(Offset.zero, ancestor: stackBox).dy;
    }
    setState(() => _drop = d);
  }

  // 연도와 월 선택 알약, top이면 목록 패널 포함
  Widget _pills(bool top) {
    // 알약 하나와 목록 패널 구성
    Widget column(_Drop d, String label, List<(String, int)> items, int selected, ValueChanged<int> onSelected) {
      return Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 46, child: _DropPill(label: label, open: _drop == d, onTap: () => _openDrop(d))),
            if (top && _drop == d) ...[
              const SizedBox(height: 10),
              _DropPanel(
                items: items,
                selected: selected,
                onSelected: (v) {
                  setState(() => _drop = null);
                  onSelected(v);
                },
              ),
            ],
          ],
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        column(_Drop.year, '$_year년', [for (final y in _years) ('$y년', y)], _year!, _pickYear),
        const SizedBox(width: 12),
        column(_Drop.month, '$_month월', [for (final m in _months) ('$m월', m)], _month!, (m) => setState(() {
              _month = m;
              _detail = null;
              _selDay = null;
            })),
      ],
    );
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: const AppMenuDrawer(current: AppMenuItem.history),
      body: SafeArea(
        child: Stack(
          key: _stackKey,
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Row(
                    children: [
                      Builder(
                        builder: (context) => CircleIconButton(
                          icon: Icons.menu_rounded,
                          iconColor: AppColors.textPrimary,
                          onPressed: () => Scaffold.of(context).openDrawer(),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: Text('히스토리', style: appText(22, weight: FontWeight.w700))),
                      CircleIconButton(icon: Icons.search_rounded, iconColor: AppColors.accent, onPressed: () => openSearchPanel(context)),
                    ],
                  ),
                ),
                // 현재 대화방, 누르면 변경
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 0, 0),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: _pickRoom,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.chat_bubble_rounded, size: 14, color: AppColors.accent),
                            const SizedBox(width: 6),
                            Text(_roomName(), style: appText(14, weight: FontWeight.w700, color: AppColors.accent)),
                            const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.accent),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_showPills)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: SizedBox(key: _pillsKey, height: 46, child: _pills(false)),
                  ),
                Expanded(child: _body()),
              ],
            ),
            // 드롭다운이 열리면 배경을 어둡게 처리
            if (_drop != null) ...[
              Positioned.fill(
                child: GestureDetector(onTap: () => setState(() => _drop = null), child: Container(color: const Color(0x331E2A4A))),
              ),
              Positioned(left: 16, right: 16, top: _pillsTop, child: _pills(true)),
            ],
          ],
        ),
      ),
    );
  }

  // 상태에 맞는 본문
  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null || _periods.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error ?? '이 대화방의 히스토리가 아직 없어요', textAlign: TextAlign.center, style: appText(13, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            TextButton(onPressed: () => _roomId == null ? _init() : _load(_roomId!), child: const Text('다시 시도')),
          ],
        ),
      );
    }
    final summary = _summaries[_key];
    final keywords = [...(_keywords[_key] ?? const <KeywordCount>[])]..sort((a, b) => b.count.compareTo(a.count));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        // 말풍선이 위에 오도록 키워드 카드를 먼저 그림
        Column(
          verticalDirection: VerticalDirection.up,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _detail == null
                ? _KeywordCard(keywords: keywords.take(7).toList(), onTap: _openDetail)
                : _KeywordDetailCard(
                    keyword: _detail!,
                    days: _daysOf(_detail!),
                    loading: _dailyLoading,
                    failed: _dailyFailed,
                    month: _month!,
                    selectedDay: _selDay,
                    mentioners: _selDay == null ? null : _mentionCache[_mentionKey(_selDay!)],
                    mentionFailed: _mentionFailed,
                    onBarTap: _selectBar,
                    onBack: () => setState(() {
                      _detail = null;
                      _selDay = null;
                    }),
                  ),
            const SizedBox(height: 14),
            _SummaryCard(key: ValueKey(_key), summary: summary, faces: _faces),
          ],
        ),
      ],
    );
  }
}

// 드롭다운 종류
enum _Drop { year, month }

// 연도와 월 선택 알약
class _DropPill extends StatelessWidget {
  const _DropPill({required this.label, required this.open, required this.onTap});

  final String label;
  final bool open;
  final VoidCallback onTap;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(left: 16, right: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(23)),
        child: Row(
          children: [
            Expanded(child: Center(child: Text(label, style: appText(16, weight: FontWeight.w700)))),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: open ? AppColors.accent : AppColors.tileBg, shape: BoxShape.circle),
              child: Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 20, color: open ? Colors.white : AppColors.accent),
            ),
          ],
        ),
      ),
    );
  }
}

// 선택 목록 패널, 5개 초과 시 스크롤
class _DropPanel extends StatefulWidget {
  const _DropPanel({required this.items, required this.selected, required this.onSelected});

  // 표시 글자와 값 목록
  final List<(String, int)> items;
  final int selected;
  final ValueChanged<int> onSelected;

  // 상태 객체 생성
  @override
  State<_DropPanel> createState() => _DropPanelState();
}

class _DropPanelState extends State<_DropPanel> {
  static const double _itemHeight = 40;
  static const double _gap = 4;
  late final ScrollController _scroll;

  // 초기값 설정
  @override
  void initState() {
    super.initState();
    // 선택 항목이 가운데 보이도록 스크롤 위치 설정
    final index = widget.items.indexWhere((e) => e.$2 == widget.selected);
    _scroll = ScrollController(initialScrollOffset: index <= 2 ? 0 : (index - 2) * (_itemHeight + _gap));
  }

  // 자원 해제
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 5 * _itemHeight + 4 * _gap),
        child: Scrollbar(
          controller: _scroll,
          thumbVisibility: widget.items.length > 5,
          child: ListView.separated(
            controller: _scroll,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemCount: widget.items.length,
            separatorBuilder: (_, _) => const SizedBox(height: _gap),
            itemBuilder: (_, i) {
              final (text, value) = widget.items[i];
              final on = value == widget.selected;
              return GestureDetector(
                onTap: () => widget.onSelected(value),
                child: Container(
                  height: _itemHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: on ? AppColors.accent : const Color(0xFFF1F3FB), borderRadius: BorderRadius.circular(20)),
                  child: Text(text, style: appText(on ? 15 : 14, weight: on ? FontWeight.w700 : FontWeight.w500, color: on ? Colors.white : AppColors.textSecondary)),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// 요약과 주요 연락처 카드
class _SummaryCard extends StatefulWidget {
  const _SummaryCard({super.key, required this.summary, required this.faces});

  final HistorySummary? summary;
  final Map<String, Uint8List> faces;

  // 상태 객체 생성
  @override
  State<_SummaryCard> createState() => _SummaryCardState();
}

class _SummaryCardState extends State<_SummaryCard> {
  int? _sel;

  static const double _avatar = 48;
  static const double _gap = 14;
  static const double _runGap = 12;
  static const double _itemHeight = 48 + 6 + 18;
  static const double _bubbleWidth = 230;

  // 바깥 화면과 분리한 요약 전용 스크롤
  final ScrollController _summaryScroll = ScrollController();

  // 자원 해제
  @override
  void dispose() {
    _summaryScroll.dispose();
    super.dispose();
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    final contacts = summary?.contacts ?? const <HistoryContact>[];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('주요 사건 요약', style: appText(16, weight: FontWeight.w700)),
          const SizedBox(height: 14),
          // 긴 글은 칸 안에서 스크롤
          SizedBox(
            height: 84,
            child: Scrollbar(
              controller: _summaryScroll,
              child: SingleChildScrollView(
                controller: _summaryScroll,
                child: Text(
                  (summary?.text ?? '').isEmpty ? '이 달의 요약이 없어요' : summary!.text,
                  style: appText(13, color: AppColors.textPrimary).copyWith(height: 1.75),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('주요 연락처', style: appText(14, weight: FontWeight.w700)),
              Text('${contacts.length}명', style: appText(11, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, box) => _contacts(contacts, box.maxWidth)),
        ],
      ),
    );
  }

  // 연락처 아바타와 소개 말풍선
  Widget _contacts(List<HistoryContact> contacts, double width) {
    final perRun = ((width + _gap) / (_avatar + _gap)).floor().clamp(1, 99);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Wrap(
          spacing: _gap,
          runSpacing: _runGap,
          children: [
            for (var i = 0; i < contacts.length; i++)
              GestureDetector(
                onTap: () => setState(() => _sel = _sel == i ? null : i),
                child: SizedBox(
                  width: _avatar,
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          _avatarOf(contacts[i].name, i),
                          // 선택한 연락처 테두리 강조
                          if (_sel == i)
                            Positioned(
                              left: -4,
                              right: -4,
                              top: -4,
                              bottom: -4,
                              child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.accent, width: 2.5))),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 18,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: _sel == i ? const Color(0xFFDCE3FA) : null, borderRadius: BorderRadius.circular(9)),
                        child: Text(
                          contacts[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appText(11, weight: _sel == i ? FontWeight.w700 : FontWeight.w500, color: _sel == i ? AppColors.accent : AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (_sel != null && _sel! < contacts.length) _bubble(contacts[_sel!], perRun, width),
      ],
    );
  }

  // 얼굴 사진이 없으면 기본 아바타
  Widget _avatarOf(String name, int index) {
    final bytes = widget.faces[name];
    if (bytes == null) return PersonAvatar(index: index, size: _avatar);
    return ClipOval(child: Image.memory(bytes, width: _avatar, height: _avatar, fit: BoxFit.cover, gaplessPlayback: true));
  }

  // 연락처 소개 말풍선
  Widget _bubble(HistoryContact c, int perRun, double width) {
    final row = _sel! ~/ perRun;
    final col = _sel! % perRun;
    final centerX = col * (_avatar + _gap) + _avatar / 2;
    final w = _bubbleWidth < width ? _bubbleWidth : width;
    final left = (centerX - w / 2).clamp(0.0, width - w);
    final top = (row + 1) * _itemHeight + row * _runGap + 6;
    final text = (c.shortBio ?? '').trim().isNotEmpty ? c.shortBio!.trim() : ((c.description ?? '').trim().isNotEmpty ? c.description!.trim() : '소개가 아직 없어요');
    return Positioned(
      left: left,
      top: top,
      width: w,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment(((centerX - left) / w) * 2 - 1, 0),
            child: CustomPaint(size: const Size(14, 7), painter: _UpArrow()),
          ),
          Container(
            width: w,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: const Color(0xFFECEFFC), borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.accent.withValues(alpha: 0.6))),
            child: Text(text, style: appText(12.5, color: AppColors.textPrimary).copyWith(height: 1.5)),
          ),
        ],
      ),
    );
  }
}

// 말풍선 꼭지 페인터
class _UpArrow extends CustomPainter {
  // 캔버스에 그리기
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, 0)
      ..lineTo(size.width, size.height);
    canvas.drawPath(path, Paint()..color = const Color(0xFFECEFFC)..style = PaintingStyle.fill);
    canvas.drawPath(path, Paint()..color = AppColors.accent.withValues(alpha: 0.6)..style = PaintingStyle.stroke..strokeWidth = 1);
  }

  // 다시 그릴지 판단
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// 키워드 순위 카드
class _KeywordCard extends StatelessWidget {
  const _KeywordCard({required this.keywords, required this.onTap});

  final List<KeywordCount> keywords;
  final ValueChanged<String> onTap;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final max = keywords.isEmpty ? 1 : keywords.first.count;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('키워드', style: appText(16, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('키워드를 누르면 일별 그래프가 나타나요', style: appText(11, color: AppColors.textSecondary)),
          const SizedBox(height: 14),
          for (final k in keywords)
            InkWell(
              onTap: () => onTap(k.word),
              child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  SizedBox(width: 80, child: Text(k.word, maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(13, weight: FontWeight.w700))),
                  Expanded(
                    child: Stack(
                      children: [
                        Container(height: 10, decoration: BoxDecoration(color: AppColors.rowBg, borderRadius: BorderRadius.circular(5))),
                        FractionallySizedBox(
                          widthFactor: (k.count / max).clamp(0.02, 1.0),
                          child: Container(
                            height: 10,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(5),
                              gradient: const LinearGradient(colors: [Color(0xFF8CA0EA), AppColors.accent]),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 36, child: Text('${k.count}', textAlign: TextAlign.right, style: appText(13, color: AppColors.textSecondary))),
                ],
              ),
              ),
            ),
        ],
      ),
    );
  }
}

// 키워드 일별 막대 그래프 카드
class _KeywordDetailCard extends StatelessWidget {
  const _KeywordDetailCard({
    required this.keyword,
    required this.days,
    required this.loading,
    required this.failed,
    required this.month,
    required this.selectedDay,
    required this.mentioners,
    required this.mentionFailed,
    required this.onBarTap,
    required this.onBack,
  });

  final String keyword;
  final List<(int, int)> days;
  final bool loading;
  final bool failed;
  final int month;
  final int? selectedDay;
  final List<KeywordMentioner>? mentioners;
  final bool mentionFailed;
  final ValueChanged<int> onBarTap;
  final VoidCallback onBack;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('키워드 상세보기', style: appText(16, weight: FontWeight.w700))),
              OutlinedButton.icon(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded, size: 16, color: AppColors.accent),
                label: Text('키워드 목록', style: appText(12, weight: FontWeight.w700, color: AppColors.accent)),
                style: OutlinedButton.styleFrom(
                  shape: const StadiumBorder(),
                  side: const BorderSide(color: AppColors.accent),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('막대를 누르면 그 날 언급한 사람을 볼 수 있어요.', style: appText(11, color: AppColors.textSecondary)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFFDDE3F7))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(3))),
                    const SizedBox(width: 8),
                    Text('"$keyword" 일별 언급 횟수', style: appText(13, weight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 16),
                Text('언급 횟수', style: appText(11, weight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (loading)
                  const SizedBox(height: 190, child: Center(child: CircularProgressIndicator()))
                else if (failed || days.isEmpty)
                  SizedBox(height: 190, child: Center(child: Text(failed ? '일별 데이터를 불러오지 못했어요' : '이 달에는 언급이 없어요', style: appText(12, color: AppColors.textSecondary))))
                else
                  _DailyBarChart(
                    days: days,
                    selectedDay: selectedDay,
                    onBarTap: onBarTap,
                    tooltipTitle: selectedDay == null ? '' : '$month월 $selectedDay일 · ${days.firstWhere((d) => d.$1 == selectedDay).$2}회 언급',
                    tooltipBody: mentionFailed ? '불러오지 못했어요' : (mentioners == null ? '불러오는 중…' : mentioners!.map((m) => '${m.name} ${m.count}').join(' · ')),
                  ),
                const SizedBox(height: 8),
                Center(child: Text('날짜 (언급 있는 날만 표시)', style: appText(11, weight: FontWeight.w700, color: AppColors.textSecondary))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// 날짜별 막대 그래프
class _DailyBarChart extends StatelessWidget {
  const _DailyBarChart({required this.days, required this.selectedDay, required this.onBarTap, required this.tooltipTitle, required this.tooltipBody});

  final List<(int, int)> days;
  final int? selectedDay;
  final ValueChanged<int> onBarTap;
  final String tooltipTitle;
  final String tooltipBody;

  static const double _height = 150;
  static const double _axisWidth = 26;

  static const double _tipWidth = 176;

  // 선택한 막대 위 툴팁 배치
  Widget _tooltip(double width, double slot, int top) {
    final i = days.indexWhere((d) => d.$1 == selectedDay);
    final centerX = _axisWidth + slot * (i + 0.5);
    final left = (centerX - _tipWidth / 2).clamp(0.0, width - _tipWidth);
    final barTop = (days[i].$2 / top * _height).clamp(2.0, _height);
    return Positioned(
      left: left,
      bottom: barTop + 8,
      width: _tipWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: _tipWidth,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: AppColors.textPrimary, borderRadius: BorderRadius.circular(14)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tooltipTitle, textAlign: TextAlign.center, style: appText(13, weight: FontWeight.w700, color: Colors.white)),
                const SizedBox(height: 3),
                Text(tooltipBody, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(11, color: const Color(0xFFB4C0F0))),
              ],
            ),
          ),
          // 아래쪽 꼭지
          Align(
            alignment: Alignment(((centerX - left) / _tipWidth) * 2 - 1, 0),
            child: CustomPaint(size: const Size(12, 6), painter: _TipArrow()),
          ),
        ],
      ),
    );
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final maxCount = days.map((d) => d.$2).reduce((a, b) => a > b ? a : b);
    // 눈금 최댓값은 4의 배수로 올림
    final top = ((maxCount + 3) ~/ 4) * 4;
    return LayoutBuilder(
      builder: (context, box) {
        final area = box.maxWidth - _axisWidth;
        final slot = area / days.length;
        final barWidth = (slot * 0.55).clamp(6.0, 42.0);
        // 좁으면 날짜를 건너뛰며 표시
        final labelEvery = (20 / slot).ceil().clamp(1, 99);
        return Column(
          children: [
            SizedBox(
              height: _height + 20,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // 점선 눈금과 숫자
                  for (final level in [0.0, 0.5, 1.0])
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: level * _height - 7,
                      child: Row(
                        children: [
                          SizedBox(width: _axisWidth, child: Text('${(top * level).round()}', style: appText(11, weight: FontWeight.w700))),
                          Expanded(child: level == 0 ? Container(height: 1.5, color: AppColors.textPrimary) : CustomPaint(size: const Size(double.infinity, 1), painter: _DashedLine())),
                        ],
                      ),
                    ),
                  // 막대와 숫자
                  Positioned(
                    left: _axisWidth,
                    right: 0,
                    bottom: 0,
                    height: _height + 20,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final d in days)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onBarTap(d.$1),
                            child: SizedBox(
                              width: slot,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  // 선택한 막대의 숫자는 숨김
                                  if (d.$1 != selectedDay) Text('${d.$2}', style: appText(11, weight: FontWeight.w700)),
                                  const SizedBox(height: 2),
                                  Container(
                                    width: barWidth,
                                    height: (d.$2 / top * _height).clamp(2.0, _height),
                                    decoration: BoxDecoration(
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                      // 나머지 막대는 연하게 표시
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: selectedDay == null || d.$1 == selectedDay ? const [Color(0xFF8CA0EA), AppColors.accent] : const [Color(0xFFD9DEF5), Color(0xFFC3CBF0)],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // 선택 막대의 툴팁
                  if (selectedDay != null) _tooltip(box.maxWidth, slot, top),
                ],
              ),
            ),
            const SizedBox(height: 6),
            // 언급이 있는 날짜만 표시
            Row(
              children: [
                const SizedBox(width: _axisWidth),
                for (var i = 0; i < days.length; i++)
                  SizedBox(
                    width: slot,
                    child: Center(
                      child: i % labelEvery == 0
                          ? Text('${days[i].$1}', style: appText(11, weight: FontWeight.w700, color: days[i].$1 == selectedDay ? AppColors.accent : AppColors.textPrimary))
                          : null,
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

// 점선 페인터
class _DashedLine extends CustomPainter {
  // 캔버스에 그리기
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFC9D1EE)
      ..strokeWidth = 1.2;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, 0), Offset((x + 4).clamp(0, size.width), 0), paint);
    }
  }

  // 다시 그릴지 판단
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// 삼각형 꼭지 페인터
class _TipArrow extends CustomPainter {
  // 캔버스에 그리기
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.textPrimary);
  }

  // 다시 그릴지 판단
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
