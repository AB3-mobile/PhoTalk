// 업로드 작업 상태의 형태를 정의하는 파일이다.
// This file defines the status model of an upload job.

// 메신저 파싱과 인덱싱 작업의 진행 상태
class UploadStatus {
  final String status; // running, done, error 등 서버 전달값
  final String message;
  final String? error;
  // 업로드 후 시작된 그래프 구축 작업 ID, 진행률 조회에 사용
  final String? graphJobId;
  // 서버가 정한 대화방 ID, 그래프와 관계 조회에 사용
  final String? roomId;

  const UploadStatus({
    required this.status,
    required this.message,
    this.error,
    this.graphJobId,
    this.roomId,
  });

  // 완료 여부
  bool get isDone => status == 'done';
  // 오류 여부
  bool get isError => status == 'error' || status == 'not_found';

  // JSON에서 업로드 상태 생성
  factory UploadStatus.fromJson(Map<String, dynamic> json) => UploadStatus(
        status: json['status'] as String? ?? '',
        message: json['message'] as String? ?? '',
        error: json['error'] as String?,
        graphJobId: (json['result'] is Map) ? (json['result'] as Map)['job_id'] as String? : null,
        roomId: (json['result'] is Map) ? (json['result'] as Map)['room_id'] as String? : null,
      );
}
