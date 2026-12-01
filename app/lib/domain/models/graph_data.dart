// 지식 그래프의 노드와 선 형태를 정의하는 파일이다.
// This file defines the node and edge models of the knowledge graph.

// GraphRAG가 추출한 엔티티 노드
class GraphDataNode {
  const GraphDataNode({
    required this.id,
    required this.label,
    required this.entityType,
    this.description,
    this.degree = 0,
  });

  final String id;
  final String label;
  // CHATROOM, PERSON, KEYWORD, EVENT 등 서버가 주는 종류
  final String entityType;
  final String? description;
  // 노드에 연결된 선 개수
  final int degree;

  // JSON에서 노드 생성
  factory GraphDataNode.fromJson(Map<String, dynamic> json) => GraphDataNode(
        id: '${json['id']}',
        label: (json['label'] ?? json['id']).toString(),
        entityType: (json['entity_type'] ?? '').toString(),
        description: json['description'] as String?,
        degree: (json['degree'] as num?)?.toInt() ?? 0,
      );
}

// 두 노드의 관계를 나타내는 선
class GraphDataEdge {
  const GraphDataEdge({required this.source, required this.target, this.description, this.weight});

  final String source;
  final String target;
  final String? description;
  // 관계 가중치, 클수록 굵은 선
  final double? weight;

  // JSON에서 선 생성
  factory GraphDataEdge.fromJson(Map<String, dynamic> json) => GraphDataEdge(
        source: '${json['source']}',
        target: '${json['target']}',
        description: json['description'] as String?,
        weight: (json['weight'] as num?)?.toDouble(),
      );
}

// 대화방 하나의 전체 지식 그래프
class GraphData {
  const GraphData({required this.nodes, required this.edges});

  final List<GraphDataNode> nodes;
  final List<GraphDataEdge> edges;

  // 서버 응답에서 그래프 생성
  factory GraphData.fromJson(Map<String, dynamic> json) => GraphData(
        nodes: (json['nodes'] as List? ?? []).map((e) => GraphDataNode.fromJson(e as Map<String, dynamic>)).toList(),
        edges: (json['edges'] as List? ?? []).map((e) => GraphDataEdge.fromJson(e as Map<String, dynamic>)).toList(),
      );
}
