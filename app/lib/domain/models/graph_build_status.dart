// 그래프 구축 작업 상태의 형태를 정의하는 파일이다.
// This file defines the status model of a graph building job.

// 인덱싱 작업의 진행 상태
class GraphBuildStatus {
  final String status; // queued, running, done, failed 등 서버 전달값
  final int progress; // 0부터 100까지
  final String message;

  const GraphBuildStatus({required this.status, required this.progress, required this.message});

  // 완료 여부
  bool get isDone => status == 'done' || progress >= 100;
  // 실패 여부
  bool get isFailed => status == 'failed' || status == 'error';

  // 서버 작업 목록 항목에서 상태 생성
  factory GraphBuildStatus.fromJson(Map<String, dynamic> json) => GraphBuildStatus(
        status: json['type'] as String? ?? json['status'] as String? ?? '',
        progress: (json['progress'] as num?)?.toInt() ?? 0,
        message: json['message'] as String? ?? '',
      );
}
