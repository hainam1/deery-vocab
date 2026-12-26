import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/app_language_picker.dart';
import '../../../../shared/widgets/ink_select.dart';
import '../../../language_profile/domain/entities/language_profile.dart';
import '../../domain/entities/language_country_option.dart';
import '../providers/onboarding_provider.dart';
import '../../../../core/i18n/tr.dart';

class Step2LanguageSelector extends ConsumerWidget {
  const Step2LanguageSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onboardingProvider);
    final notifier = ref.read(onboardingProvider.notifier);
    final learningOption = languageCountryByLocale(state.data.learningLocale);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('2. Chọn ngôn ngữ và trình độ 🌏'),
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: AppColors.ink,
            fontFamily: 'Nunito',
          ),
        ),
        const SizedBox(height: 6),
        Text(
          tr('Bạn có thể đổi lại tất cả trong Cài đặt.'),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.mutedInk,
            fontFamily: 'Nunito',
          ),
        ),
        const SizedBox(height: 18),
        const AppLanguageCard(),
        const SizedBox(height: 14),
        _LanguageSelectorCard(
          controlKey: 'learning-language',
          title: tr('Ngôn ngữ muốn học'),
          subtitle: tr('Ngôn ngữ của từ vựng khi quét ảnh'),
          icon: Icons.school_rounded,
          badgeColor: AppColors.yellow,
          option: learningOption,
          errorText: state.fieldErrors['learningLocale'],
          enabled: !state.isBusy,
          onSelected: notifier.updateLearningLocale,
        ),
        const SizedBox(height: 14),
        InkSelectField<String>(
          fieldKey: const Key('proficiency-level-field'),
          label: tr('Trình độ hiện tại'),
          options: [
            for (final level in supportedProficiencyLevels)
              InkOption(value: level, label: proficiencyLabel(level)),
          ],
          value:
              supportedProficiencyLevels.contains(state.data.proficiencyLevel)
                  ? state.data.proficiencyLevel
                  : 'beginner',
          errorText: state.fieldErrors['proficiencyLevel'],
          onChanged: state.isBusy ? null : notifier.updateProficiencyLevel,
        ),
      ],
    );
  }
}

class _LanguageSelectorCard extends StatelessWidget {
  const _LanguageSelectorCard({
    required this.controlKey,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.badgeColor,
    required this.option,
    required this.errorText,
    required this.enabled,
    required this.onSelected,
  });

  final String controlKey;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color badgeColor;
  final LanguageCountryOption option;
  final String? errorText;
  final bool enabled;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'Nunito',
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 7),
        InkTapBox(
          tapKey: Key('onboarding-$controlKey-selector'),
          semanticLabel: tr('{0}, {1}, {2}. Mở danh sách tìm kiếm',
              [title, tr(option.languageName), tr(option.countryName)]),
          minHeight: 72,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          hasError: errorText != null,
          onTap: enabled ? () => _select(context) : null,
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.ink, width: 1.8),
                ),
                child: Icon(icon, size: 23),
              ),
              const SizedBox(width: 11),
              Text(option.flag, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(option.languageName),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${tr(option.countryName)} • $subtitle',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: AppColors.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 28),
            ],
          ),
        ),
        if (errorText case final error?) ...[
          const SizedBox(height: 6),
          Text(
            error,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontWeight: FontWeight.w700,
              fontFamily: 'Nunito',
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _select(BuildContext context) async {
    final locale = await showInkPicker<String>(
      context,
      title: title,
      selected: option.locale,
      searchHint: tr('Tìm quốc gia hoặc ngôn ngữ...'),
      keyPrefix: 'onboarding-$controlKey',
      options: [
        for (final option in kLanguageCountries)
          if (learningLanguageCodes.contains(option.languageCode))
            InkOption(
              key: Key('language-country-${option.countryCode}'),
              value: option.locale,
              label: tr(option.languageName),
              detail: tr(option.countryName),
              flag: option.flag,
              // The Vietnamese names and the codes work in any app language.
              search: '${option.languageName} ${option.countryName} '
                  '${option.countryCode} ${option.languageCode}',
            ),
      ],
    );
    if (locale != null) onSelected(locale);
  }
}
