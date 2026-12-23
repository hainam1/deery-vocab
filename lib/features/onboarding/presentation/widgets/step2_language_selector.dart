import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/search_text.dart';
import '../../../../shared/widgets/app_language_picker.dart';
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
    final interfaceOption = languageCountryByLocale(state.data.interfaceLocale);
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
          controlKey: 'interface-language',
          title: tr('Ngôn ngữ giao tiếp'),
          subtitle: tr('Ngôn ngữ dùng để giải nghĩa từ vựng'),
          icon: Icons.translate_rounded,
          badgeColor: const Color(0xFFBAE6FD),
          option: interfaceOption,
          errorText: state.fieldErrors['interfaceLocale'],
          enabled: !state.isBusy,
          onSelected: notifier.updateInterfaceLocale,
        ),
        const SizedBox(height: 14),
        _LanguageSelectorCard(
          controlKey: 'learning-language',
          title: tr('Ngôn ngữ muốn học'),
          subtitle: tr('Ngôn ngữ cho từ vựng và bài luyện tập'),
          icon: Icons.school_rounded,
          badgeColor: AppColors.yellow,
          option: learningOption,
          errorText: state.fieldErrors['learningLocale'],
          enabled: !state.isBusy,
          onSelected: notifier.updateLearningLocale,
        ),
        const SizedBox(height: 14),
        Text(
          tr('Trình độ hiện tại'),
          style: const TextStyle(
            fontFamily: 'Nunito',
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 7),
        DropdownButtonFormField<String>(
          key: const Key('proficiency-level-field'),
          isExpanded: true,
          initialValue: supportedProficiencyLevels.contains(
            state.data.proficiencyLevel,
          )
              ? state.data.proficiencyLevel
              : 'beginner',
          decoration: InputDecoration(
            errorText: state.fieldErrors['proficiencyLevel'],
          ),
          items: supportedProficiencyLevels
              .map(
                (level) => DropdownMenuItem(
                  value: level,
                  child: Text(proficiencyLabel(level)),
                ),
              )
              .toList(growable: false),
          onChanged: state.isBusy
              ? null
              : (value) {
                  if (value != null) notifier.updateProficiencyLevel(value);
                },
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
        Semantics(
          button: true,
          label: tr('{0}, {1}, {2}. Mở danh sách tìm kiếm',
              [title, tr(option.languageName), tr(option.countryName)]),
          excludeSemantics: true,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: errorText == null ? AppColors.ink : Colors.redAccent,
                width: 2,
              ),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.ink,
                  offset: Offset(2, 2),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: Key('onboarding-$controlKey-selector'),
                onTap: enabled ? () => _select(context) : null,
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 72),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: badgeColor,
                            borderRadius: BorderRadius.circular(10),
                            border:
                                Border.all(color: AppColors.ink, width: 1.8),
                          ),
                          child: Icon(icon, color: AppColors.ink, size: 23),
                        ),
                        const SizedBox(width: 11),
                        Text(option.flag, style: const TextStyle(fontSize: 28)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr(option.languageName),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.ink,
                                ),
                              ),
                              Text(
                                '${tr(option.countryName)} • $subtitle',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 11.5,
                                  height: 1.2,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.mutedInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.ink,
                          size: 26,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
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
    final selected = await LanguageCountryPickerDialog.show(
      context,
      title: title,
      selectedLocale: option.locale,
      controlKey: controlKey,
    );
    if (selected != null) onSelected(selected.locale);
  }
}

class LanguageCountryPickerDialog extends StatefulWidget {
  const LanguageCountryPickerDialog({
    required this.title,
    required this.selectedLocale,
    required this.controlKey,
    super.key,
  });

  final String title;
  final String selectedLocale;
  final String controlKey;

  static Future<LanguageCountryOption?> show(
    BuildContext context, {
    required String title,
    required String selectedLocale,
    required String controlKey,
  }) {
    return showDialog<LanguageCountryOption>(
      context: context,
      builder: (_) => LanguageCountryPickerDialog(
        title: title,
        selectedLocale: selectedLocale,
        controlKey: controlKey,
      ),
    );
  }

  @override
  State<LanguageCountryPickerDialog> createState() =>
      _LanguageCountryPickerDialogState();
}

class _LanguageCountryPickerDialogState
    extends State<LanguageCountryPickerDialog> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<LanguageCountryOption> get _filteredOptions {
    final query = foldSearchText(_query.trim());
    final supportedOptions = kLanguageCountries.where(
      (option) => supportedLanguageCodes.contains(option.languageCode),
    );
    if (query.isEmpty) return supportedOptions.toList(growable: false);
    return supportedOptions.where((option) {
      return foldSearchText('${option.countryName} ${tr(option.countryName)}')
              .contains(query) ||
          foldSearchText('${option.languageName} ${tr(option.languageName)}')
              .contains(query) ||
          option.countryCode.toLowerCase().contains(query) ||
          option.languageCode.toLowerCase().contains(query);
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final options = _filteredOptions;
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      key: Key('onboarding-${widget.controlKey}-dialog'),
      backgroundColor: AppColors.softWhite,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.ink, width: 2.8),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: screen.height * 0.82,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.yellow,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.ink, width: 2),
                    ),
                    child: const Icon(Icons.language_rounded),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    key: Key('onboarding-${widget.controlKey}-close'),
                    tooltip: tr('Đóng'),
                    onPressed: () => Navigator.of(context).pop(),
                    constraints:
                        const BoxConstraints.tightFor(width: 48, height: 48),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                key: Key('onboarding-${widget.controlKey}-search'),
                controller: _searchController,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: tr('Tìm quốc gia hoặc ngôn ngữ...'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: tr('Xóa tìm kiếm'),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.clear_rounded),
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                        const BorderSide(color: AppColors.ink, width: 2),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                        const BorderSide(color: AppColors.ink, width: 2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                        const BorderSide(color: AppColors.ink, width: 2.5),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: options.isEmpty
                    ? Center(
                        child: Text(
                          tr('Không tìm thấy quốc gia phù hợp.'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Nunito',
                            fontWeight: FontWeight.w700,
                            color: AppColors.mutedInk,
                          ),
                        ),
                      )
                    : Scrollbar(
                        controller: _scrollController,
                        thumbVisibility: true,
                        trackVisibility: true,
                        child: ListView.builder(
                          key: Key(
                            'onboarding-${widget.controlKey}-country-list',
                          ),
                          controller: _scrollController,
                          padding: const EdgeInsets.only(right: 10),
                          itemCount: options.length,
                          itemBuilder: (context, index) {
                            final option = options[index];
                            final selected =
                                option.locale == widget.selectedLocale;
                            return _CountryLanguageTile(
                              option: option,
                              selected: selected,
                              onTap: () => Navigator.of(context).pop(option),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountryLanguageTile extends StatelessWidget {
  const _CountryLanguageTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final LanguageCountryOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${tr(option.countryName)}, ${tr(option.languageName)}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: selected ? AppColors.yellow : Colors.white,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            key: Key('language-country-${option.countryCode}'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              constraints: const BoxConstraints(minHeight: 58),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.ink, width: 1.8),
              ),
              child: Row(
                children: [
                  Text(option.flag, style: const TextStyle(fontSize: 28)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          tr(option.countryName),
                          style: const TextStyle(
                            fontFamily: 'Nunito',
                            fontWeight: FontWeight.w900,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          tr(option.languageName),
                          style: const TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    const Icon(Icons.check_circle_rounded,
                        color: AppColors.darkGreen),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
