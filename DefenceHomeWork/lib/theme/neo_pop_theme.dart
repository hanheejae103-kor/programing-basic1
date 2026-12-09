import 'package:flutter/material.dart';

/// 핀터레스트 1번 레퍼런스 감성: 딥 잉크(#191825) + 화이트(#FFFFFF) + 웜 피치(#F6B88C) + 오가닉 웨이브
class NeoPopTheme {
  // 핵심 에디토리얼 팔레트
  static const Color ink = Color(0xFF191825);
  static const Color inkSoft = Color(0xFF28263A);
  static const Color peach = Color(0xFFF6B88C);
  static const Color peachDeep = Color(0xFFE8955E);
  static const Color peachSoft = Color(0xFFFFF1E6);

  // 캔버스 & 표면 컬러
  static const Color lightCanvas = Color(0xFFFFFFFF);
  static const Color darkCanvas = Color(0xFF13121D);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color darkCard = Color(0xFF201E2E);

  // 테두리 & 보조 포인트
  static const Color lightInk = ink;
  static const Color darkBorder = Color(0xFF3A3752);
  static const Color darkShadow = Color(0xFF0A0910);

  static const Color electricPurple = ink;
  static const Color neonMint = Color(0xFF34D399);
  static const Color popCoral = Color(0xFFFF6B6B);
  static const Color popYellow = peachSoft;

  static Color canvas(bool isDark) => isDark ? darkCanvas : lightCanvas;
  static Color card(bool isDark) => isDark ? darkCard : lightCard;
  static Color border(bool isDark) => isDark ? darkBorder : ink;
  static Color shadow(bool isDark) => isDark ? darkShadow : ink;

  /// 깔끔한 1.5px 잉크 아웃라인 에디토리얼 카드 데코레이션
  static BoxDecoration cardDecoration({
    required bool isDark,
    Color? color,
    Color? borderColor,
    double radius = 22,
    double borderWidth = 1.5,
    double shadowOffset = 0,
  }) {
    return BoxDecoration(
      color: color ?? card(isDark),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? border(isDark),
        width: borderWidth,
      ),
      boxShadow: shadowOffset > 0
          ? [
              BoxShadow(
                color: shadow(isDark).withValues(alpha: isDark ? 0.35 : 0.12),
                offset: Offset(0, shadowOffset),
                blurRadius: shadowOffset * 2,
              ),
            ]
          : null,
    );
  }

  /// 딥 잉크 다크 스포트라이트 카드 (1번 레퍼런스의 Планы/Динамика 다크 블록 감성)
  static BoxDecoration darkInkCardDecoration({
    double radius = 24,
    Color? borderColor,
  }) {
    return BoxDecoration(
      color: ink,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? const Color(0xFF2E2C42),
        width: 1.5,
      ),
    );
  }

  /// 그라데이션 배너 데코레이션 (하위 호환 유지)
  static BoxDecoration gradientCardDecoration({
    required bool isDark,
    required List<Color> colors,
    double radius = 24,
    double shadowOffset = 0,
  }) {
    return BoxDecoration(
      gradient: LinearGradient(
        colors: colors,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isDark ? darkBorder : ink,
        width: 1.5,
      ),
    );
  }
}

/// 1번 레퍼런스 상단 딥 잉크 헤더의 오가닉 웨이브 하단 클리퍼
class WaveBottomClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height - 22)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height + 4,
        size.width * 0.52,
        size.height - 16,
      )
      ..quadraticBezierTo(
        size.width * 0.78,
        size.height - 34,
        size.width,
        size.height - 12,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
