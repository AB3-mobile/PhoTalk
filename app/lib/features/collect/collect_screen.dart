// 대화방과 사진을 모으는 데이터 수집 화면을 담당하는 파일이다.
// This file handles the data collection screen for chatrooms and photos.

import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/platform_drop_target.dart';
import '../../core/app_text.dart';
import '../menu/app_menu_drawer.dart';
import 'add_chat_screen.dart';
import 'collect_controller.dart';
import 'collect_data.dart';
import 'confirm_screen.dart';
import 'photo_select_screen.dart';
import '../search/search_panel.dart';
import 'widgets/chat_section.dart';
import 'widgets/circle_icon_button.dart';
import 'widgets/next_button.dart';
import 'widgets/photo_section.dart';

// 데이터 수집 화면
class CollectScreen extends StatefulWidget {
  const CollectScreen({super.key});

  // 상태 객체 생성
  @override
  State<CollectScreen> createState() => _CollectScreenState();
}

class _CollectScreenState extends State<CollectScreen> {
  final CollectController _c = CollectController();
  bool _dragging = false;

  // 자원 해제
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // 하단 알림 표시
  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // 대화방 추가 화면에서 확정한 값 반영
  Future<void> _addChat({DroppedFile? dropped}) async {
    final picked = await Navigator.push<PickedChat>(
      context,
      MaterialPageRoute(builder: (_) => AddChatScreen(initial: dropped)),
    );
    if (picked != null) _c.addPending(picked);
  }

  // 대화방 수정 또는 삭제
  Future<void> _editChat(int index) async {
    if (index < _c.uploadedCount) {
      _toast('이미 서버에 올린 대화방은 수정할 수 없어요');
      return;
    }
    final result = await Navigator.push<Object>(
      context,
      MaterialPageRoute(builder: (_) => AddChatScreen(existing: _c.pendingChats[index])),
    );
    if (result is PickedChat) {
      _c.replacePending(index, result);
    } else if (result == kDeleteChat) {
      _c.removePending(index);
    }
  }

  // 끌어다 놓은 txt 파일로 추가 화면 열기
  Future<void> _onDrop(List<dynamic> files) async {
    setState(() => _dragging = false);
    if (files.isEmpty) return;
    final f = files.first;
    final name = f.name as String;
    if (!name.toLowerCase().endsWith('.txt')) {
      _toast('.txt 대화 파일만 놓을 수 있어요');
      return;
    }
    await _addChat(dropped: DroppedFile(name: name, bytes: await f.readAsBytes()));
  }

  // 사진 선택 화면 열기
  void _pickPhotos() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PhotoSelectScreen(controller: _c)),
    );
  }

  // 수집 확인 화면으로 이동
  void _goConfirm() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ConfirmScreen(controller: _c)),
    );
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        // 사진은 선택 사항이라 대화방만으로 진행 가능
        final canNext = _c.pendingChats.isNotEmpty;
        return PlatformDropTarget(
          onDragEntered: (_) => setState(() => _dragging = true),
          onDragExited: (_) => setState(() => _dragging = false),
          onDragDone: (d) => _onDrop(d.files),
          child: Scaffold(
            backgroundColor: AppColors.background,
            drawer: const AppMenuDrawer(current: AppMenuItem.collect),
            body: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _Header(),
                          const SizedBox(height: 22),
                          Text('데이터 수집', style: appText(22, weight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Text('대화와 사진을 가져와 주세요', style: appText(12.5, color: AppColors.textSecondary)),
                          const SizedBox(height: 20),
                          ChatSection(chats: _c.pendingChats, onAdd: _addChat, onTapChat: _editChat, dragging: _dragging),
                          const SizedBox(height: 14),
                          PhotoSection(
                            photoCount: _c.photoCount,
                            namedCount: _c.namedCount,
                            photos: _c.selectedPhotoFiles,
                            onPick: _pickPhotos,
                            onRemove: _c.deselectAt,
                            // 참여자가 없으면 사진 선택 차단
                            enabled: _c.pendingChats.isNotEmpty,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    child: Column(
                      children: [
                        Text(
                          canNext ? '준비됐어요. 사진은 없어도 괜찮아요' : '대화방을 추가하면 다음으로 넘어갈 수 있어요',
                          style: appText(11.5, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 10),
                        NextButton(enabled: canNext, onPressed: _goConfirm),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// 메뉴와 검색 버튼 줄
class _Header extends StatelessWidget {
  const _Header();

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        CircleIconButton(
          icon: Icons.menu_rounded,
          iconColor: AppColors.textPrimary,
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
        CircleIconButton(icon: Icons.search_rounded, iconColor: AppColors.accent, onPressed: () => openSearchPanel(context)),
      ],
    );
  }
}
