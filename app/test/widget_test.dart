// 시작 화면에서 데이터 수집 화면으로 넘어가는지 확인하는 파일이다.
// This file tests the transition from the start screen to the data collection screen.

import 'package:flutter_test/flutter_test.dart';

import 'package:photalk/data/mock/chatroom_repository_mock.dart';
import 'package:photalk/main.dart';

// Mock 저장소로 시작 버튼 동작 검증
void main() {
  testWidgets('시작 화면에서 시작하기를 누르면 데이터 수집 화면이 열린다 (Mock 사용)',
      (WidgetTester tester) async {
    await tester.pumpWidget(
        PhoTalkApp(chatroomRepository: ChatroomRepositoryMock()));

    expect(find.text('PhoTalk'), findsOneWidget);
    expect(find.text('시작하기'), findsOneWidget);

    await tester.tap(find.text('시작하기'));
    await tester.pumpAndSettle();

    // 화면 제목과 메뉴 항목의 글자가 겹쳐 하나 이상 존재 여부만 확인
    expect(find.text('데이터 수집'), findsWidgets);
    expect(find.text('+ 대화방 추가'), findsOneWidget);
  });
}
