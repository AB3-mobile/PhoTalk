// 사람 사진을 원형으로 보여 주는 파일이다.
// This file shows a circular photo of a person.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api_config.dart';
import '../../../domain/repositories/photo_repository.dart';
import '../../collect/widgets/person_avatar.dart';

// 얼굴 사진, 서버 아바타, 기본 아바타 순서로 표시
class PersonPhoto extends StatefulWidget {
  const PersonPhoto({super.key, required this.name, this.avatarUrl, this.size = 48});

  final String name;
  final String? avatarUrl;
  final double size;

  // 같은 이름의 중복 요청 방지
  static final Map<String, Future<Uint8List?>> _pending = {};
  // 얼굴이 없으면 30초 동안 재요청 안 함
  static final Map<String, DateTime> _missing = {};

  // 상태 객체 생성
  @override
  State<PersonPhoto> createState() => _PersonPhotoState();
}

class _PersonPhotoState extends State<PersonPhoto> {
  Uint8List? _face;

  // 초기값 설정
  @override
  void initState() {
    super.initState();
    _loadFace();
  }

  // 이름 변경 시 다시 조회
  @override
  void didUpdateWidget(covariant PersonPhoto old) {
    super.didUpdateWidget(old);
    if (old.name != widget.name) {
      _face = null;
      _loadFace();
    }
  }

  // 저장된 얼굴 조회
  Future<void> _loadFace() async {
    final name = widget.name;
    final missedAt = PersonPhoto._missing[name];
    if (missedAt != null && DateTime.now().difference(missedAt) < const Duration(seconds: 30)) return;
    final repo = context.read<PhotoRepository>();
    final future = PersonPhoto._pending.putIfAbsent(name, () async {
      try {
        return await repo.getPersonFace(name, random: true);
      } catch (_) {
        return null;
      }
    });
    final bytes = await future;
    PersonPhoto._pending.remove(name);
    if (bytes == null) {
      PersonPhoto._missing[name] = DateTime.now();
      return;
    }
    // 화면을 열 때마다 저장된 얼굴 중 임의 선택
    if (mounted && widget.name == name) setState(() => _face = bytes);
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    // 이름이 같으면 같은 색
    final fallback = PersonAvatar(index: widget.name.codeUnits.fold<int>(0, (a, b) => a + b), size: size);
    // 저장된 얼굴 사진
    final face = _face;
    if (face != null) {
      return ClipOval(child: Image.memory(face, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true));
    }
    // 서버 아바타, 없으면 기본 아바타
    final url = widget.avatarUrl;
    if (url == null || url.isEmpty) return fallback;
    final full = url.startsWith('http') ? url : '$apiBaseUrl$url';
    return ClipOval(
      child: Image.network(
        full,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
        loadingBuilder: (_, child, progress) => progress == null ? child : fallback,
      ),
    );
  }
}
