// Design tokens - warm neo-brutalist EdTech palette.
import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Shared neo-brutalist EdTech palette.
  static const ink = Color(0xFF1A1A1A);
  static const mutedInk = Color(0xFF555555);
  static const cream = Color(0xFFFAF6EA);
  static const softWhite = Color(0xFFFFFDF7);
  static const yellow = Color(0xFFFFD36B);
  static const neonYellow = Color(0xFFF4FF00);
  static const lime = Color(0xFFA3E635);
  static const coral = Color(0xFFF8785B);
  static const mint = Color(0xFF70E0BC);
  static const blue = Color(0xFF35A7F7);
  static const pink = Color(0xFFEAB0C1);
  static const lavender = Color(0xFFC678E8);
  static const darkGreen = Color(0xFF31483D);

  static const duoGreen = Color(0xFF58CC02);
  static const duoOrange = Color(0xFFFF9600);
  static const duoBlue = Color(0xFF1CB0F6);
  static const paleGold = Color(0xFFFFF2CC);
  static const capyBrown = Color(0xFFD2A374);

  // The bright colours above are for surfaces. As text or as an icon on a light
  // surface they are too pale, so these darker ones take their place.
  static const redText = Color(0xFFB42318);
  static const orangeText = Color(0xFFC2410C);
  static const greenText = Color(0xFF2F7A00);
  static const blueText = Color(0xFF0B6FA8);

  /// How far apart two solid colours are, from 1 (the same) to 21. Text needs
  /// 4.5, large text and icons need 3 (WCAG).
  static double contrast(Color a, Color b) {
    final lights = [a.computeLuminance(), b.computeLuminance()]..sort();
    return (lights.last + .05) / (lights.first + .05);
  }

  /// [wanted] when it can be read on [surface], otherwise ink or white,
  /// whichever stands out more.
  static Color readableOn(Color surface, {Color? wanted}) {
    final solid = Color.alphaBlend(surface, softWhite);
    if (wanted != null && contrast(wanted, solid) >= 4.5) return wanted;
    return contrast(ink, solid) >= contrast(Colors.white, solid)
        ? ink
        : Colors.white;
  }
}
