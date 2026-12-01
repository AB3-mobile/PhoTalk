// 만든 그래프에 인물 사진을 추가하는 화면을 담당하는 파일이다.
// This file handles adding photos of people to an existing graph.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_colors.dart';
import '../../core/app_text.dart';
import '../../domain/models/person.dart';
import '../../domain/repositories/photo_repository.dart';
import '../collect/collect_controller.dart';
import '../collect/photo_select_screen.dart';
import '../collect/widgets/next_button.dart';
import '../collect/widgets/picked_photo_image.dart';
import '../collect/widgets/sub_screen_scaffold.dart';
import 'room_select_screen.dart';

// 사진 추가 흐름 실행, 하나라도 올리면 true
Future<bool> openPhotoAdd(BuildContext context) async {
  final people = await Navigator.push<List<Person>>(context, MaterialPageRoute(builder: (_) => const RoomSelectScreen()));
  if (people == null || !context.mounted) return false;
  // 대화방 인물을 이름 후보로 전달
  final c = CollectController()..setKnownPeople(people);
  // 수집 화면 재사용
  final picked = await Navigator.push<bool>(
    context,
    MaterialPageRoute(builder: (_) => PhotoSelectScreen(controller: c)),
  );
  if (picked != true || !context.mounted || c.selectedPhotos.isEmpty) return false;
  final done = await Navigator.push<bool>(
    context,
    MaterialPageRoute(builder: (_) => PhotoUploadScreen(controller: c)),
  );
  return done == true;
}

// 사진 업로드 상태
enum _Phase { waiting, uploading, done, failed }

// 업로드 진행 화면
class PhotoUploadScreen extends StatefulWidget {
  const PhotoUploadScreen({super.key, required this.controller});

  final CollectController controller;

  // 상태 객체 생성
  @override
  State<PhotoUploadScreen> createState() => _PhotoUploadScreenState();
}

class _PhotoUploadScreenState extends State<PhotoUploadScreen> {
  late final int _count = widget.controller.selectedPhotos.length;
  late final List<_Phase> _phase = List.filled(_count, _Phase.waiting);
  late final List<int> _faces = List.filled(_count, 0);
  late final List<String> _error = List.filled(_count, '');
  bool _running = false;

  // 초기값 설정
  @override
  void initState() {
    super.initState();
    _run();
  }

  // 남은 사진 차례로 업로드
  Future<void> _run() async {
    final c = widget.controller;
    final repo = context.read<PhotoRepository>();
    setState(() => _running = true);
    for (var i = 0; i < _count && mounted; i++) {
      if (_phase[i] == _Phase.done) continue;
      setState(() => _phase[i] = _Phase.uploading);
      final photo = c.photos[c.selectedPhotos[i]];
      try {
        // 다른 얼굴은 선택한 대화방 참여자만 매칭
        final faces = await repo.uploadPhoto(
          bytes: photo.bytes,
          fileName: photo.name,
          name: c.photoNames[c.selectedPhotos[i]],
          candidates: c.candidateNames,
        );
        if (!mounted) return;
        setState(() {
          _phase[i] = _Phase.done;
          _faces[i] = faces;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _phase[i] = _Phase.failed;
          _error[i] = '$e'.replaceFirst('Exception: ', '');
        });
      }
    }
    if (mounted) setState(() => _running = false);
  }

  // 실패한 사진 여부
  bool get _hasFailed => _phase.contains(_Phase.failed);
  // 완료한 사진 수
  int get _doneCount => _phase.where((p) => p == _Phase.done).length;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return PopScope(
      // 업로드 중 뒤로가기 차단
      canPop: !_running,
      onPopInvokedWithResult: (_, _) {},
      child: SubScreenScaffold(
        title: '사진 추가',
        body: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          itemCount: _count,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final id = c.selectedPhotos[i];
            final name = c.photoNames[id];
            return Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  SizedBox(width: 52, height: 52, child: PickedPhotoImage(photo: c.photos[id], radius: 12)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name ?? '이름 없음', style: appText(14, weight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(
                          _phase[i] == _Phase.failed ? _error[i] : c.photos[id].name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: appText(11, color: _phase[i] == _Phase.failed ? AppColors.error : AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _status(i),
                ],
              ),
            );
          },
        ),
        bottom: NextButton(
          label: _running ? '올리는 중 $_doneCount / $_count' : (_hasFailed ? '실패한 사진 다시 올리기' : '완료'),
          enabled: !_running,
          onPressed: _hasFailed ? _run : () => Navigator.pop(context, _doneCount > 0),
        ),
      ),
    );
  }

  // 사진별 상태 표시
  Widget _status(int i) {
    switch (_phase[i]) {
      case _Phase.waiting:
        return Text('대기', style: appText(12, color: AppColors.textSecondary));
      case _Phase.uploading:
        return const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));
      case _Phase.done:
        return Text('얼굴 ${_faces[i]}개', style: appText(12, weight: FontWeight.w700, color: AppColors.success));
      case _Phase.failed:
        return const Icon(Icons.error_outline_rounded, size: 20, color: AppColors.error);
    }
  }
}
