// 앱 시작 화면을 담당하는 파일이다.
// This file handles the start screen.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/app_colors.dart';
import '../collect/collect_screen.dart';
import 'widgets/network_illustration.dart';
import 'widgets/start_background.dart';

// 시작 화면
class StartScreen extends StatelessWidget {
  const StartScreen({super.key});

  // 수집 화면으로 이동
  void _onStart(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const CollectScreen()),
    );
  }

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StartBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              // 화면 크기에 맞춘 일러스트 크기
              final side = math.min(
                math.min(box.maxWidth * 0.86, 320.0),
                box.maxHeight * 0.45,
              );
              return Column(
                children: [
                  const Spacer(flex: 3),
                  NetworkIllustration(side: side),
                  const Spacer(flex: 2),
                  Text(
                    'PhoTalk',
                    style: GoogleFonts.oswald(
                      color: Colors.white,
                      fontSize: 44,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 22),
                  _StartButton(onPressed: () => _onStart(context)),
                  const Spacer(flex: 2),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// 시작하기 버튼
class _StartButton extends StatelessWidget {
  const _StartButton({required this.onPressed});

  final VoidCallback onPressed;

  // 화면 구성
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 3,
      shadowColor: Colors.black45,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onPressed,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '시작하기',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(width: 10),
              CircleAvatar(
                radius: 11,
                backgroundColor: AppColors.primary,
                child: Icon(Icons.arrow_forward, size: 14, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
