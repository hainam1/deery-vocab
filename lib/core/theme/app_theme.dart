import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

const softPageTransitionDuration = Duration(milliseconds: 280);
const softPageReverseTransitionDuration = Duration(milliseconds: 240);

Widget buildSoftPageTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
    return child;
  }

  final curvedAnimation = animation.drive(
    CurveTween(curve: Curves.easeOutCubic),
  );

  return FadeTransition(
    opacity: curvedAnimation,
    child: SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 0.018),
        end: Offset.zero,
      ).animate(curvedAnimation),
      child: child,
    ),
  );
}

class _SoftTransitionsBuilder extends PageTransitionsBuilder {
  const _SoftTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return buildSoftPageTransition(
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}

class AppTheme {
  AppTheme._();

  static final _softTransitionsTheme = PageTransitionsTheme(
    builders: Map<TargetPlatform, PageTransitionsBuilder>.fromIterable(
      TargetPlatform.values,
      value: (_) => const _SoftTransitionsBuilder(),
    ),
  );

  /// Same ink outline as the Settings dialogs, for every plain dialog.
  static const _dialogTheme = DialogThemeData(
    backgroundColor: AppColors.softWhite,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(24)),
      side: BorderSide(color: AppColors.ink, width: 2.5),
    ),
    titleTextStyle: TextStyle(
      fontFamily: 'Nunito',
      fontSize: 20,
      height: 1.2,
      fontWeight: FontWeight.w900,
      color: AppColors.ink,
    ),
    contentTextStyle: TextStyle(
      fontFamily: 'Nunito',
      fontSize: 15,
      height: 1.45,
      fontWeight: FontWeight.w600,
      color: AppColors.mutedInk,
    ),
  );

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        fontFamily: 'Nunito',
        brightness: Brightness.light,
        colorSchemeSeed: AppColors.duoGreen,
        scaffoldBackgroundColor: AppColors.paleGold,
        pageTransitionsTheme: _softTransitionsTheme,
        dialogTheme: _dialogTheme,
      );

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        fontFamily: 'Nunito',
        brightness: Brightness.dark,
        colorSchemeSeed: AppColors.duoGreen,
        scaffoldBackgroundColor: AppColors.darkBackground,
        pageTransitionsTheme: _softTransitionsTheme,
      );
}
