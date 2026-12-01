// 지식 그래프를 힘 기반 배치로 그리고 조작하는 파일이다.
// This file draws the knowledge graph with a force layout and handles interaction.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../../core/app_colors.dart';
import '../../core/app_text.dart';
import '../../domain/models/graph_data.dart';
import '../../domain/repositories/photo_repository.dart';
import 'force_simulation.dart';

// 노드 종류별 색
Color _typeColor(String t) {
  switch (t) {
    case 'CHATROOM':
      return AppColors.nodeRoom;
    case 'PERSON':
      return AppColors.nodePerson;
    case 'KEYWORD':
      return AppColors.nodeKeyword;
    case 'ATTACHMENT':
      return AppColors.nodeFile;
    case 'DATE':
      return AppColors.nodeDate;
    case 'NAMEDENTITY':
      return AppColors.nodeEntity;
    case 'EVENT':
      return AppColors.nodeEvent;
    default:
      return AppColors.nodePhoto;
  }
}

// 노드 종류의 한글 이름
String _typeLabel(String t) {
  switch (t) {
    case 'CHATROOM':
      return '대화방';
    case 'PERSON':
      return '인물';
    case 'KEYWORD':
      return '키워드';
    case 'ATTACHMENT':
      return '첨부';
    case 'DATE':
      return '날짜';
    case 'NAMEDENTITY':
      return '개체';
    case 'EVENT':
      return '이벤트';
    default:
      return t.isEmpty ? '기타' : t;
  }
}

// 지식 그래프 표시 위젯
class ForceGraphView extends StatefulWidget {
  const ForceGraphView({super.key, required this.data});

  final GraphData data;

  // 상태 객체 생성
  @override
  State<ForceGraphView> createState() => _ForceGraphViewState();
}

class _ForceGraphViewState extends State<ForceGraphView> with SingleTickerProviderStateMixin {
  late Set<String> _enabled;
  List<GraphDataNode> _nodes = [];
  List<(int, int)> _links = [];
  List<double> _weights = [];
  List<Set<int>> _adj = [];
  List<double> _radius = [];
  late ForceSimulation _sim;
  final ValueNotifier<int> _rev = ValueNotifier(0);
  late final Ticker _ticker;
  // 화면 좌표는 월드 좌표에 비율을 곱하고 이동값을 더함
  double _scale = 1;
  Offset _offset = Offset.zero;
  Size _size = Size.zero;
  bool _needFit = true;
  int _selected = -1;
  int _dragging = -1;
  int _hovered = -1;
  final Map<String, ui.Image?> _faces = {};
  double _baseScale = 1;
  Offset _baseOffset = Offset.zero;
  Offset _startFocal = Offset.zero;
  final Map<String, TextPainter> _labels = {};

  // 초기값 설정
  @override
  void initState() {
    super.initState();
    _enabled = <String>{};
    _ticker = createTicker(_onTick);
    _rebuild();
    _loadFaces();
  }

  // 자원 해제
  @override
  void dispose() {
    for (final img in _faces.values) {
      img?.dispose();
    }
    _ticker.dispose();
    _rev.dispose();
    super.dispose();
  }

  // 프레임마다 시뮬레이션 진행, 식으면 정지
  void _onTick(Duration _) {
    if (_sim.isIdle) {
      _ticker.stop();
      return;
    }
    _sim.tick();
    _rev.value++;
  }

  // 시뮬레이션 재가동
  void _wake(double alpha) {
    _sim.reheat(alpha);
    if (!_ticker.isActive) _ticker.start();
  }

  // 선택한 종류로 노드와 선 재구성
  void _rebuild() {
    final old = <String, (double, double)>{};
    if (_nodes.isNotEmpty) {
      for (var i = 0; i < _nodes.length; i++) {
        old[_nodes[i].id] = (_sim.x[i], _sim.y[i]);
      }
    }
    final nodes = widget.data.nodes.where((n) => _enabled.isEmpty || _enabled.contains(n.entityType)).toList();
    final idx = {for (var i = 0; i < nodes.length; i++) nodes[i].id: i};
    final links = <(int, int)>[];
    final weights = <double>[];
    final adj = List.generate(nodes.length, (_) => <int>{});
    for (final e in widget.data.edges) {
      final s = idx[e.source], t = idx[e.target];
      if (s == null || t == null || s == t) continue;
      links.add((s, t));
      weights.add(e.weight ?? 1);
      adj[s].add(t);
      adj[t].add(s);
    }
    // 연결이 많을수록 큰 노드, 제곱근 비례
    var dMin = 1 << 30, dMax = 0;
    for (final n in nodes) {
      dMin = math.min(dMin, n.degree);
      dMax = math.max(dMax, n.degree);
    }
    final radius = [
      for (final n in nodes)
        n.entityType == 'CHATROOM'
            ? 26.0
            : 6 + 18 * math.sqrt(dMax == dMin ? 0.0 : (n.degree - dMin) / (dMax - dMin)),
    ];
    _nodes = nodes;
    _links = links;
    _weights = weights;
    _adj = adj;
    _radius = radius;
    _selected = -1;
    _hovered = -1;
    _labels.clear();
    _sim = ForceSimulation(radius: radius, links: links, seed: [for (final n in nodes) old[n.id]]);
    // 첫 표시 전에 미리 배치 계산
    final warm = math.min(150, 40 + 4000000 ~/ math.max(1, nodes.length * nodes.length));
    for (var i = 0; i < warm && !_sim.isIdle; i++) {
      _sim.tick();
    }
    _needFit = true;
    _rev.value++;
    _wake(0.3);
  }

  // 인물 노드의 얼굴 사진 조회
  Future<void> _loadFaces() async {
    final repo = context.read<PhotoRepository>();
    final names = {for (final n in widget.data.nodes) if (n.entityType == 'PERSON') n.label};
    await Future.wait(names.map((name) async {
      ui.Image? img;
      try {
        final bytes = await repo.getPersonFace(name);
        if (bytes != null) {
          final codec = await ui.instantiateImageCodec(bytes);
          img = (await codec.getNextFrame()).image;
        }
      } catch (_) {
      // 서버 연결 실패나 깨진 사진은 얼굴 없이 표시
      }
      if (!mounted) {
        img?.dispose();
        return;
      }
      _faces[name] = img;
    }));
    if (mounted) _rev.value++;
  }

  // 얼굴을 표시할 노드 번호, 없으면 -1
  int get _faceNode {
    final i = _hovered >= 0 ? _hovered : _selected;
    if (i < 0 || i >= _nodes.length || _nodes[i].entityType != 'PERSON') return -1;
    return _faces[_nodes[i].label] == null ? -1 : i;
  }

  // 마우스 아래 노드 저장 후 다시 그림
  void _onHover(PointerHoverEvent e) {
    // 커진 노드 위에서는 상태 유지, 깜빡임 방지
    if (_hovered >= 0 && _faceNode == _hovered) {
      final w = _toWorld(e.localPosition);
      final r = math.max(_radius[_hovered], 36 / _scale);
      final dx = _sim.x[_hovered] - w.dx, dy = _sim.y[_hovered] - w.dy;
      if (dx * dx + dy * dy <= r * r) return;
    }
    final h = _hit(e.localPosition);
    if (h == _hovered) return;
    setState(() => _hovered = h);
    _rev.value++;
  }

  // 마우스가 벗어나면 선택 해제
  void _onExit(PointerExitEvent _) {
    if (_hovered < 0) return;
    setState(() => _hovered = -1);
    _rev.value++;
  }

  // 전체 노드가 보이도록 비율과 위치 조정
  void _fit() {
    if (_size == Size.zero || _nodes.isEmpty) return;
    var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
    for (var i = 0; i < _nodes.length; i++) {
      minX = math.min(minX, _sim.x[i] - _radius[i]);
      maxX = math.max(maxX, _sim.x[i] + _radius[i]);
      minY = math.min(minY, _sim.y[i] - _radius[i]);
      maxY = math.max(maxY, _sim.y[i] + _radius[i]);
    }
    final w = math.max(maxX - minX, 1), h = math.max(maxY - minY, 1);
    _scale = math.min((_size.width - 32) / w, (_size.height - 32) / h).clamp(0.05, 2.0);
    _offset = Offset(_size.width / 2 - (minX + maxX) / 2 * _scale, _size.height / 2 - (minY + maxY) / 2 * _scale);
    _rev.value++;
  }

  // 화면 좌표를 월드 좌표로 변환
  Offset _toWorld(Offset p) => (p - _offset) / _scale;

  // 해당 위치의 노드 번호, 없으면 -1
  int _hit(Offset p) {
    final w = _toWorld(p);
    for (var i = _nodes.length - 1; i >= 0; i--) {
      final reach = math.max(_radius[i], 16 / _scale) + 4 / _scale;
      final dx = _sim.x[i] - w.dx, dy = _sim.y[i] - w.dy;
      if (dx * dx + dy * dy <= reach * reach) return i;
    }
    return -1;
  }

  // 탭한 노드 선택, 빈 곳은 해제
  void _onTap(TapUpDetails d) {
    setState(() => _selected = _hit(d.localPosition));
    _rev.value++;
  }

  // 제스처 시작값 저장
  void _onScaleStart(ScaleStartDetails d) {
    _baseScale = _scale;
    _baseOffset = _offset;
    _startFocal = d.localFocalPoint;
    _dragging = d.pointerCount == 1 ? _hit(d.localFocalPoint) : -1;
    if (_dragging >= 0) {
      final w = _toWorld(d.localFocalPoint);
      _sim.fx[_dragging] = w.dx;
      _sim.fy[_dragging] = w.dy;
      _sim.alphaTarget = 0.3;
      _wake(0.3);
    }
  }

  // 드래그, 이동, 확대 처리
  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (_dragging >= 0) {
      // 붙잡은 노드를 고정해 이웃이 따라오게 함
      final w = _toWorld(d.localFocalPoint);
      _sim.fx[_dragging] = w.dx;
      _sim.fy[_dragging] = w.dy;
      return;
    }
    // 빈 곳은 이동, 두 손가락은 확대와 축소
    final s = (_baseScale * d.scale).clamp(0.05, 4.0);
    final world = (_startFocal - _baseOffset) / _baseScale;
    _scale = s;
    _offset = d.localFocalPoint - world * s;
    _rev.value++;
  }

  // 휠과 트랙패드로 커서 기준 확대
  void _onPointerSignal(PointerSignalEvent e) {
    double factor;
    if (e is PointerScrollEvent) {
      factor = math.exp(-e.scrollDelta.dy * 0.002);
    } else if (e is PointerScaleEvent) {
      factor = e.scale;
    } else {
      return;
    }
    GestureBinding.instance.pointerSignalResolver.register(e, (_) {
      final s = (_scale * factor).clamp(0.05, 4.0);
      final world = (e.localPosition - _offset) / _scale;
      _scale = s;
      _offset = e.localPosition - world * s;
      _rev.value++;
    });
  }

  // 제스처 종료 처리
  void _onScaleEnd(ScaleEndDetails d) {
    if (_dragging >= 0) {
      // 고정 해제 후 시뮬레이션 감속
      _sim.fx[_dragging] = null;
      _sim.fy[_dragging] = null;
      _sim.alphaTarget = 0;
      _dragging = -1;
    }
  }

  // 노드 종류 켜기와 끄기
  void _toggle(String type) {
    setState(() {
      _enabled = _enabled.contains(type) ? ({..._enabled}..remove(type)) : {..._enabled, type};
      _rebuild();
    });
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    for (final n in widget.data.nodes) {
      counts[n.entityType] = (counts[n.entityType] ?? 0) + 1;
    }
    final types = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return Column(
      children: [
        // 노드 종류 선택 드롭다운, 선택이 없으면 전체 표시
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: MenuAnchor(
              menuChildren: [
                for (final t in types)
                  CheckboxMenuButton(
                    closeOnActivate: false,
                    value: _enabled.contains(t),
                    onChanged: (_) => _toggle(t),
                    trailingIcon: CircleAvatar(radius: 5, backgroundColor: _typeColor(t)),
                    child: Text('${_typeLabel(t)} ${counts[t]}', style: appText(13, color: AppColors.textPrimary)),
                  ),
              ],
              builder: (context, controller, _) => OutlinedButton(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.only(left: 16, right: 4)),
                onPressed: () => controller.isOpen ? controller.close() : controller.open(),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _enabled.isEmpty ? '전체' : types.where(_enabled.contains).map(_typeLabel).join(', '),
                      style: appText(13, color: AppColors.textPrimary),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final size = Size(box.maxWidth, box.maxHeight);
              if (size != _size) {
                _size = size;
                if (_needFit) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      _fit();
                      _needFit = false;
                    }
                  });
                }
              } else if (_needFit) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && _needFit) {
                    _fit();
                    _needFit = false;
                  }
                });
              }
              return ClipRect(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: MouseRegion(
                        cursor: _hovered >= 0 ? SystemMouseCursors.click : MouseCursor.defer,
                        onHover: _onHover,
                        onExit: _onExit,
                        child: Listener(
                          onPointerSignal: _onPointerSignal,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapUp: _onTap,
                            onScaleStart: _onScaleStart,
                            onScaleUpdate: _onScaleUpdate,
                            onScaleEnd: _onScaleEnd,
                            child: CustomPaint(painter: _ForcePainter(this)),
                          ),
                        ),
                      ),
                    ),
                    if (_selected >= 0 && _selected < _nodes.length) Positioned(left: 8, right: 8, bottom: 8, child: _infoCard(_nodes[_selected])),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // 선택한 노드 정보 카드
  Widget _infoCard(GraphDataNode n) {
    final desc = (n.description ?? '').trim();
    return Material(
      color: Colors.white,
      elevation: 3,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${_typeLabel(n.entityType)} · 연결 ${n.degree}개', style: appText(11, color: _typeColor(n.entityType), weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(n.label, style: appText(16, weight: FontWeight.w700)),
            if (desc.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(desc, maxLines: 5, overflow: TextOverflow.ellipsis, style: appText(12, color: AppColors.textSecondary)),
            ],
          ],
        ),
      ),
    );
  }
}

// 그래프 페인터
class _ForcePainter extends CustomPainter {
  _ForcePainter(this.s) : super(repaint: s._rev);

  final _ForceGraphViewState s;

  // 라벨 재사용을 위한 캐시
  TextPainter _label(String text) {
    return s._labels.putIfAbsent(text, () {
      final t = text.length > 12 ? '${text.substring(0, 12)}…' : text;
      return TextPainter(
        text: TextSpan(text: t, style: appText(11, color: AppColors.textPrimary)),
        textDirection: TextDirection.ltr,
      )..layout();
    });
  }

  // 캔버스에 그리기
  @override
  void paint(Canvas canvas, Size size) {
    final nodes = s._nodes;
    if (nodes.isEmpty) return;
    final sim = s._sim;
    canvas.save();
    canvas.translate(s._offset.dx, s._offset.dy);
    canvas.scale(s._scale);
    final sel = s._selected;
    final near = sel >= 0 && sel < nodes.length ? s._adj[sel] : const <int>{};
    var wMax = 1.0;
    for (final w in s._weights) {
      wMax = math.max(wMax, w);
    }
    // 가중치가 클수록 굵은 선, 선택 시 연결선 강조
    final line = Paint()..style = PaintingStyle.stroke;
    for (var k = 0; k < s._links.length; k++) {
      final (a, b) = s._links[k];
      final on = sel >= 0 && (a == sel || b == sel);
      line
        ..strokeWidth = (0.6 + 2.2 * s._weights[k] / wMax) / math.sqrt(s._scale.clamp(0.5, 3.0))
        ..color = on ? AppColors.accent : AppColors.edgeThin.withValues(alpha: sel >= 0 ? 0.25 : 0.7);
      canvas.drawLine(Offset(sim.x[a], sim.y[a]), Offset(sim.x[b], sim.y[b]), line);
    }
    // 종류별 색, 선택 시 이웃이 아닌 노드는 흐림
    final fill = Paint();
    for (var i = 0; i < nodes.length; i++) {
      final dim = sel >= 0 && i != sel && !near.contains(i);
      fill.color = _typeColor(nodes[i].entityType).withValues(alpha: dim ? 0.25 : 1);
      final c = Offset(sim.x[i], sim.y[i]);
      canvas.drawCircle(c, s._radius[i], fill);
      if (i == sel) {
        canvas.drawCircle(c, s._radius[i] + 3, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = AppColors.accent);
      }
    }
    // 충분히 큰 노드와 선택 노드에만 이름 표시
    final faceNode = s._faceNode;
    for (var i = 0; i < nodes.length; i++) {
      if (i == faceNode) continue;
      final shown = i == sel || (sel >= 0 && near.contains(i)) || s._radius[i] * s._scale >= 9 || s._scale > 1.6;
      if (!shown) continue;
      final tp = _label(nodes[i].label);
      tp.paint(canvas, Offset(sim.x[i] - tp.width / 2, sim.y[i] + s._radius[i] + 2));
    }
    _paintFace(canvas);
    canvas.restore();
  }

  // 선택한 인물 노드를 키워 얼굴 표시
  void _paintFace(Canvas canvas) {
    final i = s._faceNode;
    if (i < 0) return;
    final img = s._faces[s._nodes[i].label]!;
    final c = Offset(s._sim.x[i], s._sim.y[i]);
    // 화면 지름 약 72px 이상 보장
    final r = math.max(s._radius[i], 36 / s._scale);
    final circle = Rect.fromCircle(center: c, radius: r);

    canvas.drawCircle(c + Offset(0, 2 / s._scale), r + 1 / s._scale, Paint()
      ..color = const Color(0x401E2A4A)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 / s._scale));
    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      circle,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
    canvas.drawCircle(c, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 / s._scale
      ..color = _typeColor('PERSON'));

    // 가려진 이름을 원 아래에 다시 표시
    final tp = _label(s._nodes[i].label);
    tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy + r + 3 / s._scale));
  }

  // 다시 그릴지 판단
  @override
  bool shouldRepaint(covariant _ForcePainter old) => false;
}
