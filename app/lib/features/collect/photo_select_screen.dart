// 기기에서 사진을 가져와 고르는 화면을 담당하는 파일이다.
// This file handles the screen for picking photos from the device.

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/app_text.dart';
import 'collect_controller.dart';
import 'collect_data.dart';
import 'name_input_screen.dart';
import 'widgets/next_button.dart';
import 'widgets/picked_photo_image.dart';
import 'widgets/sub_screen_scaffold.dart';

// 사진 선택 화면
class PhotoSelectScreen extends StatefulWidget {
  const PhotoSelectScreen({super.key, required this.controller});

  final CollectController controller;

  // 상태 객체 생성
  @override
  State<PhotoSelectScreen> createState() => _PhotoSelectScreenState();
}

class _PhotoSelectScreenState extends State<PhotoSelectScreen> {
  late final List<int> _selected = List.of(widget.controller.selectedPhotos);

  // 사진 선택 또는 해제
  void _toggle(int id) {
    setState(() {
      _selected.contains(id) ? _selected.remove(id) : _selected.add(id);
    });
  }

  // 사진 선택창에서 가져온 사진을 바로 선택
  Future<void> _pick() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: kPhotoExtensions,
    );
    if (files.isEmpty) return;
    final picked = <PickedPhoto>[];
    for (final f in files) {
      picked.add(PickedPhoto(name: f.name, bytes: await f.readAsBytes()));
    }
    if (!mounted) return;
    final ids = widget.controller.addPhotos(picked);
    setState(() => _selected.addAll(ids));
  }

  // 선택 저장 후 이름 입력 화면 이동
  Future<void> _next() async {
    final before = widget.controller.snapshotSelection();
    widget.controller.setSelection(_selected);
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => NameInputScreen(controller: widget.controller)),
    );
    if (done != true) {
      widget.controller.restoreSelection(before);
      return;
    }
    if (mounted) Navigator.pop(context, true);
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final photos = widget.controller.photos;
    return SubScreenScaffold(
      title: '사진 선택',
      body: Column(
        children: [
          const SizedBox(height: 12),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              // 첫 칸은 사진 추가 버튼
              itemCount: photos.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) return _AddTile(onTap: _pick);
                final id = i - 1;
                return _PhotoTile(
                  photo: photos[id],
                  order: _selected.indexOf(id) + 1, // 0이면 선택 안 됨
                  onTap: () => _toggle(id),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('${_selected.length}장 선택됨', style: appText(14, weight: FontWeight.w700)),
                GestureDetector(
                  onTap: () => setState(_selected.clear),
                  child: Text('전체 해제', style: appText(12, weight: FontWeight.w700, color: AppColors.textSecondary)),
                ),
              ],
            ),
          ),
        ],
      ),
      bottom: NextButton(label: '다음 · 이름 입력', enabled: _selected.isNotEmpty, onPressed: _next),
    );
  }
}

// 사진 추가 칸
class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});

  final VoidCallback onTap;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.pickAreaBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.dashed),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add_photo_alternate_outlined, size: 24, color: AppColors.accent),
            const SizedBox(height: 4),
            Text('사진 추가', style: appText(10.5, weight: FontWeight.w700, color: AppColors.accent)),
          ],
        ),
      ),
    );
  }
}

// 사진 한 칸, 선택 순서 표시
class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.photo, required this.order, required this.onTap});

  final PickedPhoto photo;
  final int order;
  final VoidCallback onTap;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final selected = order > 0;
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PickedPhotoImage(photo: photo, radius: 12),
          if (selected)
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.accent, width: 2.5),
              ),
            ),
          Positioned(
            top: 6,
            right: 6,
            child: Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? AppColors.accent : Colors.white.withValues(alpha: 0.7),
              ),
              child: selected
                  ? Text('$order', style: appText(10.5, weight: FontWeight.w700, color: Colors.white))
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
