// 웹과 PC에서만 파일 끌어놓기를 켜는 파일이다.
// This file enables file drag and drop only on web and desktop.

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

// 모바일에서는 child만 그대로 반환하는 끌어놓기 영역
class PlatformDropTarget extends StatelessWidget {
  const PlatformDropTarget({
    super.key,
    required this.child,
    this.onDragEntered,
    this.onDragExited,
    this.onDragDone,
  });

  final Widget child;
  final void Function(DropEventDetails)? onDragEntered;
  final void Function(DropEventDetails)? onDragExited;
  final void Function(DropDoneDetails)? onDragDone;

  // 안드로이드와 iOS 여부 판별, 모바일 브라우저 웹은 끌어놓기 허용
  static bool get _isMobile =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  // 플랫폼에 따라 끌어놓기 영역 적용 여부 결정
  @override
  Widget build(BuildContext context) {
    if (_isMobile) return child;
    return DropTarget(
      onDragEntered: onDragEntered,
      onDragExited: onDragExited,
      onDragDone: onDragDone,
      child: child,
    );
  }
}
