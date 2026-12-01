// 사진 얼굴 매칭 결과의 형태를 정의하는 파일이다.
// This file defines the face matching result models of a photo.

// 얼굴 하나의 매칭 결과, 매칭 실패 시 name은 null
class FaceMatch {
  const FaceMatch({this.name, this.similarity});

  final String? name;
  // 0부터 1까지의 코사인 유사도, 매칭 실패 시 null
  final double? similarity;

  // JSON에서 얼굴 매칭 생성
  factory FaceMatch.fromJson(Map<String, dynamic> json) => FaceMatch(
        name: json['name'] as String?,
        similarity: (json['similarity'] as num?)?.toDouble(),
      );
}

// 사진 한 장의 매칭 결과, 얼굴은 큰 순서로 전달
class PhotoMatch {
  const PhotoMatch({required this.faceCount, required this.faces});

  final int faceCount;
  final List<FaceMatch> faces;

  // JSON에서 사진 매칭 결과 생성
  factory PhotoMatch.fromJson(Map<String, dynamic> json) => PhotoMatch(
        faceCount: json['face_count'] as int? ?? 0,
        faces: [
          for (final f in (json['faces'] as List? ?? const [])) FaceMatch.fromJson(f as Map<String, dynamic>),
        ],
      );

  // 가장 큰 얼굴을 주인공으로 판단, 업로드 시 이름 확정 대상
  FaceMatch? get main => faces.isEmpty ? null : faces.first;
  // 주인공 얼굴의 이름
  String? get bestName => main?.name;
  // 주인공 얼굴의 유사도
  double? get bestSimilarity => main?.similarity;
}
