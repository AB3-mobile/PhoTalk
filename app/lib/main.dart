// 앱을 실행하고 화면에서 사용할 저장소 구현을 연결하는 파일이다.
// This file starts the app and wires up the repository implementations used by the screens.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_theme.dart';
import 'data/api/chatroom_repository_api.dart';
import 'data/api/graph_repository_api.dart';
import 'data/api/history_repository_api.dart';
import 'data/api/people_repository_api.dart';
import 'data/api/photo_repository_api.dart';
import 'data/api/relationship_repository_api.dart';
import 'data/api/search_repository_api.dart';
import 'data/api/stats_repository_api.dart';
import 'domain/repositories/chatroom_repository.dart';
import 'domain/repositories/graph_repository.dart';
import 'domain/repositories/history_repository.dart';
import 'domain/repositories/people_repository.dart';
import 'domain/repositories/photo_repository.dart';
import 'domain/repositories/relationship_repository.dart';
import 'domain/repositories/search_repository.dart';
import 'features/search/recent_searches.dart';
import 'domain/repositories/stats_repository.dart';
import 'features/start/start_screen.dart';

// 앱 실행 시작점
void main() {
  runApp(PhoTalkApp());
}

// 앱 전체를 구성하는 최상위 위젯
class PhoTalkApp extends StatelessWidget {
  // 테스트에서 Mock 주입 가능, 기본값은 서버 Api 구현
  PhoTalkApp({super.key, ChatroomRepository? chatroomRepository, PeopleRepository? peopleRepository})
      : chatroomRepository = chatroomRepository ?? ChatroomRepositoryApi(),
        peopleRepository = peopleRepository ?? PeopleRepositoryApi();

  final ChatroomRepository chatroomRepository;
  final PeopleRepository peopleRepository;

  // 저장소 Provider 등록 후 시작 화면 표시
  @override
  Widget build(BuildContext context) {
    // 사용할 구현을 정하는 유일한 위치
    return MultiProvider(
      providers: [
        Provider<ChatroomRepository>.value(value: chatroomRepository),
        Provider<RelationshipRepository>(
            create: (_) => RelationshipRepositoryApi()),
        Provider<StatsRepository>(create: (_) => StatsRepositoryApi()),
        Provider<GraphRepository>(create: (_) => GraphRepositoryApi()),
        Provider<HistoryRepository>(create: (_) => HistoryRepositoryApi()),
        Provider<PeopleRepository>.value(value: peopleRepository),
        Provider<PhotoRepository>(create: (_) => PhotoRepositoryApi()),
        Provider<SearchRepository>(create: (_) => SearchRepositoryApi()),
        ChangeNotifierProvider<RecentSearches>(create: (_) => RecentSearches()),
      ],
      child: MaterialApp(
        title: 'PhoTalk',
        theme: buildAppTheme(),
        home: const StartScreen(),
      ),
    );
  }
}
