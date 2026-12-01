// 사진 업로드와 얼굴 조회 인터페이스를 정의하는 파일이다.
// This file defines the interface for photo upload and face queries.

import 'dart:typed_data';

import '../models/photo_match.dart';

// 사진 저장 시 얼굴 벡터 추출, 이름이 있으면 해당 인물과 연결
abstract class PhotoRepository {
  // 사진 업로드 후 얼굴 수 반환
  // candidates가 있으면 나머지 얼굴의 자동 매칭 대상 제한
  Future<int> uploadPhoto({
    required List<int> bytes,
    required String fileName,
    String? name,
    List<String>? candidates,
  });

  // 저장 없이 아는 사람과 얼굴 비교
  Future<PhotoMatch> matchPhoto({
    required List<int> bytes,
    required String fileName,
    List<String>? candidates,
  });

  // 저장된 얼굴의 정사각형 JPEG 반환, 없으면 null
  // random이면 저장된 얼굴 중 임의 선택
  Future<Uint8List?> getPersonFace(String name, {bool random = false});
}
