import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'ink_shape.dart';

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

  /// The only look of the app: every surface is a light colour, so a second
  /// theme for phones in dark mode would put white text on cream.
  static ThemeData get light => ThemeData(
        useMaterial3: true,
        fontFamily: 'Nunito',
        brightness: Brightness.light,
        colorSchemeSeed: AppColors.duoGreen,
        scaffoldBackgroundColor: AppColors.paleGold,
        pageTransitionsTheme: _softTransitionsTheme,
        // Browsers and desktops would shrink every button below 48 pixels.
        materialTapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
        dialogTheme: _dialogTheme,
        canvasColor: AppColors.softWhite,
        filledButtonTheme:
            FilledButtonThemeData(style: _button(AppColors.yellow)),
        elevatedButtonTheme:
            ElevatedButtonThemeData(style: _button(AppColors.yellow)),
        outlinedButtonTheme:
            OutlinedButtonThemeData(style: _button(AppColors.softWhite)),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: AppColors.ink,
            disabledForegroundColor: AppColors.mutedInk,
            textStyle: _buttonText,
          ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(foregroundColor: AppColors.ink),
        ),
        cardTheme: const CardThemeData(
          color: AppColors.softWhite,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: InkShape(borderRadius: BorderRadius.all(Radius.circular(16))),
        ),
        chipTheme: const ChipThemeData(
          backgroundColor: AppColors.softWhite,
          selectedColor: AppColors.mint,
          surfaceTintColor: Colors.transparent,
          side: BorderSide(color: AppColors.ink, width: 2),
          shape: StadiumBorder(),
          checkmarkColor: AppColors.ink,
          labelStyle: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: WidgetStateInputBorder.resolveWith(_inputBorder),
          hintStyle: TextStyle(color: AppColors.mutedInk),
          labelStyle: TextStyle(
            color: AppColors.mutedInk,
            fontWeight: FontWeight.w700,
          ),
          floatingLabelStyle: TextStyle(
            color: AppColors.ink,
            fontWeight: FontWeight.w800,
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: AppColors.softWhite,
          surfaceTintColor: Colors.transparent,
          dragHandleColor: AppColors.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            side: BorderSide(color: AppColors.ink, width: 2.5),
          ),
        ),
        popupMenuTheme: const PopupMenuThemeData(
          color: AppColors.softWhite,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: InkShape(borderRadius: BorderRadius.all(Radius.circular(16))),
        ),
        switchTheme: SwitchThemeData(
          trackOutlineColor: const WidgetStatePropertyAll(AppColors.ink),
          thumbColor: const WidgetStatePropertyAll(AppColors.ink),
          trackColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? AppColors.mint
                  : AppColors.softWhite),
        ),
        checkboxTheme: CheckboxThemeData(
          side: const BorderSide(color: AppColors.ink, width: 2),
          checkColor: const WidgetStatePropertyAll(AppColors.ink),
          fillColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? AppColors.mint
                  : AppColors.softWhite),
        ),
        tabBarTheme: const TabBarThemeData(
          labelColor: AppColors.ink,
          unselectedLabelColor: AppColors.mutedInk,
          indicatorColor: AppColors.ink,
          labelStyle: _buttonText,
          unselectedLabelStyle: _buttonText,
        ),
      );

  static const _buttonText = TextStyle(
    fontFamily: 'Nunito',
    fontSize: 15,
    fontWeight: FontWeight.w800,
  );

  /// Outlined button with a hard shadow, like the StickerButton.
  static ButtonStyle _button(Color color) => ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
        textStyle: const WidgetStatePropertyAll(_buttonText),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? AppColors.mutedInk
                : AppColors.ink),
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? const Color(0xFFEBE6DC)
                : color),
        side: WidgetStateProperty.resolveWith((states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? const Color(0xFF9A948A)
                  : AppColors.ink,
              width: 2,
            )),
        shape: WidgetStateProperty.resolveWith((states) => InkShape(
              depth: states.contains(WidgetState.disabled) ||
                      states.contains(WidgetState.pressed)
                  ? 1
                  : 3,
            )),
      );

  static InputBorder _inputBorder(Set<WidgetState> states) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: states.contains(WidgetState.error)
              ? const Color(0xFFB42318)
              : states.contains(WidgetState.disabled)
                  ? const Color(0xFF9A948A)
                  : AppColors.ink,
          width: states.contains(WidgetState.focused) ? 2.8 : 2,
        ),
      );
}
