// 선택한 사람의 관계 그래프를 담당하는 파일이다.
// This file handles the relation graph of the selected person.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/app_colors.dart';
import '../../../core/app_text.dart';
import '../people_format.dart';
import 'people_style.dart';
import 'person_photo.dart';

// 그래프의 상대 인물
class RelationNode {
  const RelationNode({required this.name, required this.label, this.avatarUrl, this.messageCount});

  final String name;
  final String label;
  final String? avatarUrl;
  final int? messageCount;
}

// 가운데 사람과 관계 인물을 원형 배치
// 사람을 누르면 정보 카드 표시
class RelationGraph extends StatefulWidget {
  const RelationGraph({
    super.key,
    required this.centerName,
    required this.nodes,
    required this.onDetail,
    this.centerAvatarUrl,
  });

  final String centerName;
  final String? centerAvatarUrl;
  final List<RelationNode> nodes;
  // 상세 보기 선택 시 이름 전달
  final ValueChanged<String> onDetail;

  // 상태 객체 생성
  @override
  State<RelationGraph> createState() => _RelationGraphState();
}

class _RelationGraphState extends State<RelationGraph> {
  int? _sel;

  static const double _height = 470;
  static const double _centerY = 226;
  static const double _radiusY = 182;
  static const double _popupH = 124;

  // 목록이 줄면 선택 해제
  @override
  void didUpdateWidget(covariant RelationGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_sel != null && _sel! >= widget.nodes.length) _sel = null;
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final cx = w / 2;
        final n = widget.nodes.length;
        final rx = math.min(w / 2 - 36, 150.0);
        // 첫 사람은 맨 위, 이후 시계 방향 배치
        final pts = <Offset>[
          for (var i = 0; i < n; i++)
            Offset(
              cx + rx * math.cos(-math.pi / 2 + 2 * math.pi * i / n),
              _centerY + _radiusY * math.sin(-math.pi / 2 + 2 * math.pi * i / n),
            ),
        ];
        final center = Offset(cx, _centerY);
        return SizedBox(
          height: _height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => setState(() => _sel = null),
                ),
              ),
              Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _EdgePainter(center: center, ends: pts)))),
              // 선 위 58% 지점의 관계 이름
              for (var i = 0; i < n; i++)
                Positioned(
                  left: center.dx + (pts[i].dx - center.dx) * 0.58,
                  top: center.dy + (pts[i].dy - center.dy) * 0.58,
                  child: FractionalTranslation(
                    translation: const Offset(-0.5, -0.5),
                    child: IgnorePointer(child: _labelPill(widget.nodes[i].label)),
                  ),
                ),
              // 가운데 사람
              Positioned(
                left: cx - 40,
                top: _centerY - 40,
                child: Container(
                  width: 80,
                  height: 80,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: PeopleStyle.tint, shape: BoxShape.circle),
                  child: PersonPhoto(name: widget.centerName, avatarUrl: widget.centerAvatarUrl, size: 68),
                ),
              ),
              Positioned(
                left: cx - 60,
                top: _centerY + 44,
                width: 120,
                child: Text(
                  widget.centerName,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: appText(17, weight: FontWeight.w800, color: AppColors.accent),
                ),
              ),
              // 둘레 사람
              for (var i = 0; i < n; i++) _node(i, pts[i]),
              if (_sel != null && _sel! < n) _popup(w, center, pts[_sel!], widget.nodes[_sel!]),
            ],
          ),
        );
      },
    );
  }

  // 관계 이름 알약
  Widget _labelPill(String label) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFC9D2F3)),
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(13, weight: FontWeight.w800, color: AppColors.accent)),
    );
  }

  // 인물 노드
  Widget _node(int i, Offset p) {
    final node = widget.nodes[i];
    final on = _sel == i;
    return Positioned(
      left: p.dx - 36,
      top: p.dy - 28,
      width: 72,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _sel = on ? null : i),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: on ? AppColors.accent : Colors.transparent, width: 3),
              ),
              child: PersonPhoto(name: node.name, avatarUrl: node.avatarUrl, size: 44),
            ),
            const SizedBox(height: 2),
            Text(node.name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(14, weight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  // 선택한 사람의 카드, 위치에 따라 위아래 배치
  Widget _popup(double w, Offset center, Offset p, RelationNode node) {
    final popupW = math.min(w - 8, 250.0);
    final rawTop = p.dy < center.dy ? p.dy + 38 : p.dy - 38 - _popupH;
    final top = math.min(math.max(rawTop, 0.0), _height - _popupH);
    final count = node.messageCount;
    return Positioned(
      left: (w - popupW) / 2,
      top: top,
      width: popupW,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: PeopleStyle.border),
          boxShadow: const [BoxShadow(color: Color(0x1F2E4BAD), blurRadius: 20, offset: Offset(0, 6))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                PersonPhoto(name: node.name, avatarUrl: node.avatarUrl, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(node.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(18, weight: FontWeight.w800)),
                      Text('관계 ${node.label}', maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(13, color: AppColors.chevron)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (count != null) Text('메시지 ${formatCount(count)}', style: appText(14, weight: FontWeight.w800)),
                const Spacer(),
                Material(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => widget.onDetail(node.name),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      child: Text('상세 보기', style: appText(14, weight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// 연결선 페인터
class _EdgePainter extends CustomPainter {
  const _EdgePainter({required this.center, required this.ends});

  final Offset center;
  final List<Offset> ends;

  // 캔버스에 그리기
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFBCC6F2)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final e in ends) {
      canvas.drawLine(center, e, paint);
    }
  }

  // 다시 그릴지 판단
  @override
  bool shouldRepaint(covariant _EdgePainter old) => old.center != center || old.ends != ends;
}
