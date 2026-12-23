import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/app_language.dart';
import '../../core/i18n/app_language_provider.dart';
import '../../core/i18n/tr.dart';
import '../../core/utils/search_text.dart';
import 'ink_card.dart';

/// The current choice in one line, for a settings row or a summary.
String appLanguageSummary(AppLanguageState state) => state.chosen == null
    ? tr('Theo máy · {0}', [state.effective.nativeName])
    : state.effective.nativeName;

/// Small globe button for screens shown before the settings are reachable.
class AppLanguageButton extends ConsumerWidget {
  const AppLanguageButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appLanguageProvider).effective;
    return Semantics(
      button: true,
      label: tr('Ngôn ngữ giao diện, {0}', [language.nativeName]),
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('app-language-button'),
        behavior: HitTestBehavior.opaque,
        onTap: () => showAppLanguagePicker(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: InkCard(
              radius: 999,
              borderWidth: 2,
              elevation: 2,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.language_rounded,
                      size: 20, color: AppColors.ink),
                  const SizedBox(width: 6),
                  Text(
                    language.nativeName,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded,
                      size: 20, color: AppColors.ink),
                ],
              ),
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
  Widget build(BuildContext context, WidgetRef ref) => _LanguageRow(
        key: const Key('app-language-card'),
        title: tr('Ngôn ngữ giao diện'),
        subtitle: appLanguageSummary(ref.watch(appLanguageProvider)),
        trailing: Icons.keyboard_arrow_down_rounded,
        onTap: () => showAppLanguagePicker(context),
      );
}

Future<void> showAppLanguagePicker(BuildContext context) => showDialog<void>(
      context: context,
      builder: (_) => const AppLanguagePickerDialog(),
    );

class AppLanguagePickerDialog extends ConsumerStatefulWidget {
  const AppLanguagePickerDialog({super.key});

  @override
  ConsumerState<AppLanguagePickerDialog> createState() =>
      _AppLanguagePickerDialogState();
}

class _AppLanguagePickerDialogState
    extends ConsumerState<AppLanguagePickerDialog> {
  String _query = '';

  bool _matches(AppLanguage language) {
    final query = foldSearchText(_query.trim());
    return query.isEmpty ||
        [
          language.nativeName,
          language.englishName,
          language.vietnameseName,
          tr(language.vietnameseName),
          language.name,
        ].any((name) => foldSearchText(name).contains(query));
  }

  Future<void> _choose(AppLanguage? language) async {
    await ref.read(appLanguageProvider.notifier).choose(language);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appLanguageProvider);
    final device = state.deviceLanguage;
    final deviceShown =
        _query.trim().isEmpty || (device != null && _matches(device));
    // The device language already has the first slot.
    final others = AppLanguage.values
        .where((language) => language != device && _matches(language))
        .toList(growable: false);

    return Dialog(
      backgroundColor: AppColors.softWhite,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.ink, width: 2.8),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.sizeOf(context).height * .8,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('Ngôn ngữ giao diện'),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: tr('Đóng'),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              TextField(
                key: const Key('app-language-search'),
                onChanged: (value) => setState(() => _query = value),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: tr('Tìm ngôn ngữ...'),
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 4),
                  children: [
                    if (deviceShown)
                      _LanguageRow(
                        key: const Key('app-language-device'),
                        icon: Icons.phone_android_rounded,
                        title: device?.nativeName ??
                            state.deviceLocale.toLanguageTag(),
                        subtitle: device == null
                            ? tr(
                                'Ngôn ngữ của máy chưa có bản dịch, app sẽ dùng English')
                            : tr('Theo ngôn ngữ của máy'),
                        selected:
                            state.chosen == null || state.chosen == device,
                        onTap: () => _choose(null),
                      ),
                    for (final language in others)
                      _LanguageRow(
                        key: Key('app-language-${language.name}'),
                        title: language.nativeName,
                        subtitle: tr(language.vietnameseName),
                        selected: state.chosen == language,
                        onTap: () => _choose(language),
                      ),
                    if (!deviceShown && others.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          tr('Không tìm thấy ngôn ngữ phù hợp.'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.mutedInk,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageRow extends StatelessWidget {
  const _LanguageRow({
    super.key,
    this.icon,
    required this.title,
    required this.subtitle,
    this.selected = false,
    this.trailing,
    required this.onTap,
  });

  final IconData? icon;
  final String title;
  final String subtitle;
  final bool selected;
  final IconData? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Semantics(
          button: true,
          selected: selected,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: InkCard(
              radius: 14,
              borderWidth: 2,
              elevation: selected ? 3 : 0,
              color: selected ? AppColors.mint : AppColors.softWhite,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(icon ?? Icons.language_rounded, color: AppColors.ink),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: AppColors.mutedInk,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected || trailing != null)
                    Icon(
                      trailing ?? Icons.check_circle_rounded,
                      color: AppColors.ink,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
}
