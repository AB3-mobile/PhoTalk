// 키워드 단어 구름을 담당하는 파일이다.
// This file handles the keyword cloud.

import 'package:flutter/material.dart';

import '../../../core/app_text.dart';
import '../../../domain/models/keyword_count.dart';

// 언급이 많을수록 큰 글자의 단어 구름
class KeywordCloud extends StatelessWidget {
  const KeywordCloud({super.key, required this.keywords});

  final List<KeywordCount> keywords;

  static const _colors = [
    Color(0xFF4B63D9),
    Color(0xFF4DBFB0),
    Color(0xFF8E7BE0),
    Color(0xFF1E2A4A),
    Color(0xFF6C83E8),
    Color(0xFFE0708F),
  ];
  static const double _minSize = 18;
  static const double _maxSize = 42;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    final list = [...keywords]..sort((a, b) => b.count.compareTo(a.count));
    final top = list.take(14).toList();
    if (top.isEmpty) return const SizedBox.shrink();
    final maxC = top.first.count;
    final minC = top.last.count;
    return Container(
      constraints: const BoxConstraints(minHeight: 300),
      alignment: Alignment.center,
      padding: const EdgeInsets.only(top: 28, bottom: 20),
      child: Wrap(
        alignment: WrapAlignment.center,
        runAlignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 22,
        runSpacing: 22,
        children: [
          for (var i = 0; i < top.length; i++)
            _word(top[i], i, maxC == minC ? (_minSize + _maxSize) / 2 : _minSize + (top[i].count - minC) / (maxC - minC) * (_maxSize - _minSize)),
        ],
      ),
    );
  }

  // 키워드 한 개
  Widget _word(KeywordCount k, int index, double size) {
    final color = _colors[index % _colors.length];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k.word, style: appText(size, weight: FontWeight.w800, color: color)),
        const SizedBox(width: 3),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text('${k.count}', style: appText(12, weight: FontWeight.w700, color: const Color(0xFF8B94B3))),
        ),
      ],
    );
  }
}
