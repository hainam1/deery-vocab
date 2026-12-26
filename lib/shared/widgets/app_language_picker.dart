import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/app_language.dart';
import '../../core/i18n/app_language_provider.dart';
import '../../core/i18n/tr.dart';
import 'ink_select.dart';

/// Small globe button for screens shown before the settings are reachable.
class AppLanguageButton extends ConsumerWidget {
  const AppLanguageButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appLanguageProvider);
    void open() => showAppLanguagePicker(context);
    // The pill is lower than the 48 px a finger needs.
    return GestureDetector(
      key: const Key('app-language-button'),
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: open,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: InkTapBox(
            semanticLabel: tr('Ngôn ngữ giao diện, {0}', [language.nativeName]),
            onTap: open,
            radius: 999,
            elevation: 2,
            minHeight: 0,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.language_rounded, size: 20),
                const SizedBox(width: 6),
                Text(language.nativeName, style: const TextStyle(fontSize: 13)),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-width control for the onboarding language step.
class AppLanguageCard extends ConsumerWidget {
  const AppLanguageCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appLanguageProvider);
    return InkTapBox(
      key: const Key('app-language-card'),
      semanticLabel: tr('Ngôn ngữ giao diện, {0}', [language.nativeName]),
      onTap: () => showAppLanguagePicker(context),
      child: Row(
        children: [
          const Icon(Icons.language_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Ngôn ngữ giao diện')),
                Text(
                  language.nativeName,
                  style: const TextStyle(
                    color: AppColors.mutedInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.keyboard_arrow_down_rounded, size: 28),
        ],
      ),
    );
  }
}

Future<void> showAppLanguagePicker(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final picked = await showInkPicker<AppLanguage>(
    context,
    title: tr('Ngôn ngữ giao diện'),
    keyPrefix: 'app-language',
    selected: container.read(appLanguageProvider),
    options: [
      for (final language in AppLanguage.values)
        InkOption(
          key: Key('app-language-${language.name}'),
          value: language,
          label: language.nativeName,
          detail: tr(language.vietnameseName),
        ),
    ],
  );
  if (picked == null) return;
  container.read(appLanguageProvider.notifier).choose(picked);
}
