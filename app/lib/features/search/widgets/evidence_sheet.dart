// 검색 근거 대화를 보여 주는 시트를 담당하는 파일이다.
// This file handles the sheet showing the evidence messages.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/app_colors.dart';
import '../../../core/app_text.dart';
import '../../../domain/models/chat_block.dart';
import '../../../domain/models/search_result.dart';
import '../../../domain/repositories/photo_repository.dart';
import '../../../domain/repositories/search_repository.dart';
import '../../collect/widgets/person_avatar.dart';
import '../../people/widgets/person_photo.dart';

// 근거 대화 시트 열기
// avatarUrls는 이름별 프로필 사진 주소
Future<void> showEvidenceSheet(BuildContext context, SearchSource source, {Map<String, String> avatarUrls = const {}}) {
  final future = context.read<SearchRepository>().getChatBlock(source.account!, source.id!);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _EvidenceSheet(future: future, avatarUrls: avatarUrls),
  );
}

// 시트 본문
class _EvidenceSheet extends StatelessWidget {
  const _EvidenceSheet({required this.future, this.avatarUrls = const {}});

  final Future<ChatBlock> future;
  final Map<String, String> avatarUrls;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.7,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.disabled, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(child: Text('근거 대화', style: appText(18, weight: FontWeight.w700))),
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded, color: AppColors.chevron)),
              ],
            ),
            Expanded(
              child: FutureBuilder<ChatBlock>(
                future: future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
                  if (snap.hasError) return Center(child: Text('대화를 불러오지 못했어요', style: appText(13, color: AppColors.error)));
                  return _EvidenceMessages(block: snap.data!, avatarUrls: avatarUrls);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 말풍선 목록
class _EvidenceMessages extends StatefulWidget {
  const _EvidenceMessages({required this.block, this.avatarUrls = const {}});

  final ChatBlock block;
  final Map<String, String> avatarUrls;

  // 상태 객체 생성
  @override
  State<_EvidenceMessages> createState() => _EvidenceMessagesState();
}

class _EvidenceMessagesState extends State<_EvidenceMessages> {
  final Map<String, Uint8List> _faces = {};
  late final List<String> _names;

  // 초기값 설정
  @override
  void initState() {
    super.initState();
    _names = [
      for (final m in widget.block.messages)
        if (!m.isSystem && (m.sender ?? '').trim().isNotEmpty) m.sender!.trim(),
    ].toSet().toList();
    _loadFaces();
  }

  // 얼굴 사진 조회, 실패 시 기본 아바타
  Future<void> _loadFaces() async {
    final repo = context.read<PhotoRepository>();
    await Future.wait(_names.map((name) async {
      try {
        final bytes = await repo.getPersonFace(name, random: true);
        if (bytes != null && mounted) setState(() => _faces[name] = bytes);
      } catch (_) {}
    }));
  }

  // 사진 또는 기본 아바타
  Widget _avatar(String name) {
    final bytes = _faces[name];
    final url = widget.avatarUrls[name];
    if (bytes == null && url != null && url.isNotEmpty) return PersonPhoto(name: name, avatarUrl: url, size: 32);
    if (bytes == null) return PersonAvatar(index: _names.indexOf(name), size: 32);
    return ClipOval(child: Image.memory(bytes, width: 32, height: 32, fit: BoxFit.cover, gaplessPlayback: true));
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    final msgs = b.messages.where((m) => !m.isSystem).toList();
    return ListView(
      children: [
        Text('${b.roomName} · ${b.date}', style: appText(12, color: AppColors.textSecondary)),
        const SizedBox(height: 12),
        for (final m in msgs)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _avatar((m.sender ?? '').trim()),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${m.sender ?? ''}  ${m.time}', style: appText(11, color: AppColors.textSecondary)),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(color: AppColors.rowBg, borderRadius: BorderRadius.circular(14)),
                        child: Text(m.text, style: appText(13)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
