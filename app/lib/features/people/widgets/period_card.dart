// 분석 기간을 고르는 슬라이더 카드를 담당하는 파일이다.
// This file handles the slider card for choosing the analysis period.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/app_colors.dart';
import '../../../core/app_text.dart';
import '../people_format.dart';
import 'people_style.dart';

// 분석 기간 카드
class PeriodCard extends StatefulWidget {
  const PeriodCard({
    super.key,
    required this.first,
    required this.last,
    required this.start,
    required this.end,
    required this.onChanged,
  });

  final DateTime first;
  final DateTime last;
  final DateTime start;
  final DateTime end;
  // 손을 뗄 때 새 기간 전달
  final void Function(DateTime start, DateTime end) onChanged;

  // 상태 객체 생성
  @override
  State<PeriodCard> createState() => _PeriodCardState();
}

class _PeriodCardState extends State<PeriodCard> {
  late RangeValues _values;
  bool _dragging = false;

  // 전체 달 수
  int get _months => math.max(1, (widget.last.year - widget.first.year) * 12 + widget.last.month - widget.first.month + 1);

  // 날짜를 달 번호로 변환
  int _index(DateTime d) {
    final i = (d.year - widget.first.year) * 12 + d.month - widget.first.month;
    return math.min(math.max(i, 0), _months - 1);
  }

  // 달의 시작일, 첫 달은 첫 대화 날짜
  DateTime _startOf(int i) => i <= 0 ? widget.first : DateTime(widget.first.year, widget.first.month + i, 1);

  // 달의 마지막일, 끝 달은 마지막 대화 날짜
  DateTime _endOf(int i) => i >= _months - 1 ? widget.last : DateTime(widget.first.year, widget.first.month + i + 1, 0);

  // 현재 기간의 슬라이더 값
  RangeValues _fromWidget() => RangeValues(_index(widget.start).toDouble(), _index(widget.end).toDouble());

  // 초기값 설정
  @override
  void initState() {
    super.initState();
    _values = _fromWidget();
  }

  // 외부 기간 변경 반영
  @override
  void didUpdateWidget(covariant PeriodCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging) _values = _fromWidget();
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final n = _months;
    final start = _startOf(_values.start.round());
    final end = _endOf(_values.end.round());
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: PeopleStyle.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('분석 기간', style: appText(16, weight: FontWeight.w800)),
              const Spacer(),
              Text('${formatDot(start)} — ${formatDot(end)}', style: appText(15, weight: FontWeight.w800, color: AppColors.accent)),
            ],
          ),
          const SizedBox(height: 6),
          if (n >= 2) ...[
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 8,
                activeTrackColor: AppColors.accent,
                inactiveTrackColor: PeopleStyle.track,
                rangeTrackShape: const RoundedRectRangeSliderTrackShape(),
                rangeThumbShape: const _RingThumb(),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 13),
                overlayColor: Colors.transparent,
              ),
              child: RangeSlider(
                values: _values,
                min: 0,
                max: (n - 1).toDouble(),
                divisions: n - 1,
                onChangeStart: (_) => _dragging = true,
                onChanged: (v) => setState(() => _values = v),
                onChangeEnd: (v) {
                  _dragging = false;
                  widget.onChanged(_startOf(v.start.round()), _endOf(v.end.round()));
                },
              ),
            ),
            _labels(n),
          ] else
            _staticTrack(),
        ],
      ),
    );
  }

  // 한 달뿐이면 고정 줄 표시
  Widget _staticTrack() {
    // 손잡이 모양
    Widget ring() => Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.accent, width: 3.5),
          ),
        );
    return SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Container(
              height: 8,
              decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(4)),
            ),
          ),
          Positioned(left: 0, child: ring()),
          Positioned(right: 0, child: ring()),
        ],
      ),
    );
  }

  // 슬라이더 아래 달 이름
  Widget _labels(int n) {
    final step = n > 60 ? 12 : 6;
    final ticks = <int>[for (var i = step; i < n; i += step) i];
    return SizedBox(
      height: 18,
      child: LayoutBuilder(
        builder: (context, box) {
          const pad = 13.0;
          final w = box.maxWidth - pad * 2;
          return Stack(
            children: [
              for (final i in ticks)
                Positioned(
                  left: pad + w * i / (n - 1) - 24,
                  width: 48,
                  top: 0,
                  child: Text(
                    formatYm(DateTime(widget.first.year, widget.first.month + i)),
                    textAlign: TextAlign.center,
                    softWrap: false,
                    style: appText(10.5, color: AppColors.chevron),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// 슬라이더 손잡이
class _RingThumb extends RangeSliderThumbShape {
  const _RingThumb();

  // 손잡이 크기
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(26, 26);

  // 손잡이 그리기
  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    bool isDiscrete = false,
    bool isEnabled = false,
    bool? isOnTop,
    required SliderThemeData sliderTheme,
    TextDirection? textDirection,
    Thumb? thumb,
    bool? isPressed,
  }) {
    final canvas = context.canvas;
    canvas.drawCircle(center, 12.5, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      11,
      Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );
  }
}
