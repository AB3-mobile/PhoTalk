// 그래프 구축 진행률을 보여 주는 화면을 담당하는 파일이다.
// This file handles the screen that shows graph building progress.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_colors.dart';
import '../../core/app_text.dart';
import '../../domain/repositories/chatroom_repository.dart';
import '../../domain/repositories/photo_repository.dart';
import 'collect_controller.dart';
import 'collect_data.dart';
import 'graph_done_screen.dart';
import 'widgets/main_header.dart';
import 'widgets/next_button.dart';

// 그래프 구축 중 화면
class GraphBuildingScreen extends StatefulWidget {
  const GraphBuildingScreen({super.key, required this.controller});

  final CollectController controller;

  // 상태 객체 생성
  @override
  State<GraphBuildingScreen> createState() => _GraphBuildingScreenState();
}

class _GraphBuildingScreenState extends State<GraphBuildingScreen> {
  // 서버가 단계 이름을 주지 않아 진행률 구간으로 구분
  static const _titles = ['대화 파싱', '인물·관계 추출', '사진 매칭', '정리'];
  // 서버 진행 지점에 맞춘 단계 경계, 사진이 없으면 사진 매칭 생략
  List<int> get _bounds => widget.controller.photoCount == 0 ? [15, 82, 82, 100] : [15, 70, 82, 100];

  int _progress = 0;
  String? _error;
  Timer? _timer;

  // 초기값 설정
  @override
  void initState() {
    super.initState();
    _start();
  }

  // 자원 해제
  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // 대화방과 사진 업로드 후 2초마다 진행률 확인
  Future<void> _start() async {
    final c = widget.controller;
    final repo = context.read<ChatroomRepository>();
    final photoRepo = context.read<PhotoRepository>();
    setState(() => _progress = 1);
    try {
      while (c.uploadedCount < c.pendingChats.length && mounted) {
        final chat = c.pendingChats[c.uploadedCount];
        final jobId = await repo.uploadMessenger(
          content: chat.preview.content,
          filename: chat.preview.fileName,
          roomName: chat.displayName,
        );
        // 파싱 완료 후 구축 작업 ID 수신
        while (mounted) {
          final st = await repo.getUploadStatus(jobId);
          if (st.isError) throw Exception(st.error ?? '업로드 실패');
          if (st.isDone) {
            c.markUploaded(graphJobId: st.graphJobId, roomId: st.roomId);
            break;
          }
          await Future.delayed(const Duration(seconds: 1));
        }
      }
      // 사진 업로드, 서버에서 얼굴 벡터 추출과 이름 연결
      final photos = c.selectedPhotoFiles;
      while (c.uploadedPhotoCount < photos.length && mounted) {
        final i = c.uploadedPhotoCount;
        await photoRepo.uploadPhoto(
          bytes: photos[i].bytes,
          fileName: photos[i].name,
          name: c.photoNames[c.selectedPhotos[i]],
        );
        c.markPhotoUploaded();
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
      return;
    }
    if (!mounted) return;
    _poll();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
  }

  // 진행률 조회, 모두 끝나면 완성 화면 이동
  Future<void> _poll() async {
    final ids = widget.controller.graphJobIds;
    // 진행 중 작업이 없으면 완료 처리
    if (ids.isEmpty) return _finish();
    try {
      final repo = context.read<ChatroomRepository>();
      final all = await Future.wait(ids.map(repo.getGraphBuildStatus));
      if (!mounted) return;
      if (all.any((s) => s.isFailed)) {
        _timer?.cancel();
        setState(() => _error = all.firstWhere((s) => s.isFailed).message);
        return;
      }
      // 화면 퍼센트 감소 방지
      final lowest = all.map((s) => s.progress).reduce(math.min);
      setState(() => _progress = math.max(_progress, lowest));
      if (all.every((s) => s.isDone)) _finish();
    } catch (_) {
    // 연결 끊김은 다음 주기에 재시도
    }
  }

  // 100 표시 후 완성 화면 전환
  void _finish() {
    _timer?.cancel();
    if (!mounted) return;
    setState(() => _progress = 100);
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => GraphDoneScreen(controller: widget.controller)),
      );
    });
  }

  // 진행률에 해당하는 단계 계산
  int get _step {
    if (_progress >= 100) return 4;
    for (var i = 0; i < _bounds.length; i++) {
      if (_progress < _bounds[i]) return i;
    }
    return 3;
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final room = c.pendingChats.isNotEmpty ? c.pendingChats.first.displayName : '대화방';
    final details = [
      '메시지 ${formatCount(c.messageTotal)}개 정리',
      '인물 ${c.participantTotal}명 발견',
      c.photoCount == 0 ? '사진 없음 · 건너뜀' : '사진 ${c.photoCount}장 매칭',
      '커뮤니티 분석과 그래프 구조 정리',
    ];

    return PopScope(
      canPop: false, // 구축 중 뒤로 가기 차단
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const MainHeader(title: '그래프 만드는 중'),
                const SizedBox(height: 14),
                Text(
                  '$room · 메시지 ${formatCount(c.messageTotal)}개 · 사진 ${c.photoCount}장',
                  style: appText(12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 28),
                Center(child: _Ring(percent: _progress)),
                const SizedBox(height: 28),
                if (_error != null) ...[
                  Text('그래프를 만들지 못했어요: $_error', style: appText(12.5, color: const Color(0xFFD64545))),
                  const SizedBox(height: 12),
                  NextButton(label: '돌아가기', enabled: true, onPressed: () => Navigator.of(context).pop()),
                ] else
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                    child: Column(
                      children: [
                        for (var i = 0; i < 4; i++)
                          _StepRow(
                            title: _titles[i],
                            detail: details[i],
                            state: i < _step ? _StepState.done : (i == _step ? _StepState.current : _StepState.waiting),
                            isLast: i == 3,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// 원형 진행 그래프
class _Ring extends StatelessWidget {
  const _Ring({required this.percent});

  final int percent;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 188,
      height: 188,
      child: CustomPaint(
        painter: _RingPainter(percent / 100),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: '$percent', style: appText(38, weight: FontWeight.w700)),
                TextSpan(text: '%', style: appText(18, weight: FontWeight.w700)),
              ])),
              Text('전체 진행률', style: appText(12, weight: FontWeight.w700, color: AppColors.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

// 진행 비율만큼 호를 그리는 페인터
class _RingPainter extends CustomPainter {
  const _RingPainter(this.value);

  final double value;

  // 캔버스에 그리기
  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = const Color(0xFFE6EBFB);
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * value.clamp(0.0, 1.0),
      false,
      base..color = AppColors.accent..strokeCap = StrokeCap.round,
    );
  }

  // 다시 그릴지 판단
  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value;
}

enum _StepState { done, current, waiting }

// 단계 목록의 한 줄
class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.title,
    required this.detail,
    required this.state,
    required this.isLast,
  });

  final String title;
  final String detail;
  final _StepState state;
  final bool isLast;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final waiting = state == _StepState.waiting;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                _Dot(state: state),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: state == _StepState.done ? AppColors.accent : const Color(0xFFDDE3F3),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: appText(13.5, weight: FontWeight.w700, color: waiting ? const Color(0xFFA3ACC6) : AppColors.textPrimary)),
                        const SizedBox(height: 2),
                        Text(detail, style: appText(11, color: waiting ? const Color(0xFFA3ACC6) : AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  if (state == _StepState.done)
                    Text('완료', style: appText(11, weight: FontWeight.w700, color: AppColors.accent))
                  else if (state == _StepState.current)
                    Text('진행 중', style: appText(11, weight: FontWeight.w700, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// 단계 상태 원
class _Dot extends StatelessWidget {
  const _Dot({required this.state});

  final _StepState state;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    switch (state) {
      case _StepState.done:
        return Container(
          width: 26,
          height: 26,
          decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
          child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
        );
      case _StepState.current:
        return Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFE9EDFB),
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.accent, width: 2),
          ),
          child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle)),
        );
      case _StepState.waiting:
        return Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFDDE3F3), width: 2),
          ),
        );
    }
  }
}
