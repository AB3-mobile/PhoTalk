// 지식 그래프 조회 인터페이스를 정의하는 파일이다.
// This file defines the interface for knowledge graph queries.

import '../models/graph_data.dart';

// 지식 그래프 조회 인터페이스
abstract class GraphRepository {
  // 대화방의 노드와 선 조회
  Future<GraphData> getGraph(String chatroomId);
}
