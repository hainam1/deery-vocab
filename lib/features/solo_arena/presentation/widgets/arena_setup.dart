import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/ink_select.dart';
import '../../../onboarding/domain/entities/language_country_option.dart';
import '../../domain/arena_models.dart';

/// Colour of a level on its button and on match cards.
Color arenaLevelColor(ArenaLevel level) => switch (level) {
      ArenaLevel.easy => const Color(0xFFC9EE9B),
      ArenaLevel.medium => AppColors.yellow,
      ArenaLevel.hard => const Color(0xFFFFC078),
      ArenaLevel.extreme => const Color(0xFFFFAF94),
      ArenaLevel.mix => const Color(0xFFE3BDF3),
    };

/// Which language and how hard. Both players of a match get the same questions.
class ArenaSetupPicker extends StatelessWidget {
  const ArenaSetupPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.game,
  });

  final ArenaSetup value;

  /// Null while a request is running.
  final ValueChanged<ArenaSetup>? onChanged;

  /// Leaves out the languages this game does not work in.
  final ArenaGame? game;

  @override
  Widget build(BuildContext context) {
    final languages = [
      for (final option in kLanguageCountries)
        if (game?.availableIn(option.languageCode) ??
            arenaLanguages.contains(option.languageCode))
          option.languageCode,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkSelectField<String>(
          fieldKey: const Key('arena-language'),
          label: tr('Ngôn ngữ thi đấu'),
          labelSize: 16,
          options: languageOptions(languages),
          value: value.language,
          onChanged: onChanged == null
              ? null
              : (code) => onChanged!(value.copyWith(language: code)),
        ),
        const SizedBox(height: 16),
        _Label(tr('Mức độ')),
        LayoutBuilder(
          builder: (context, box) {
            // Two rows on a phone: four levels, then the mix of them.
            final narrow = box.maxWidth < 480;
            final columns = narrow ? 2 : 5;
            final width = (box.maxWidth - 8 * (columns - 1)) / columns;
            return Wrap(
              spacing: 8,
              runSpacing: 10,
              children: [
                for (final level in ArenaLevel.values)
                  SizedBox(
                    width: narrow && level == ArenaLevel.mix
                        ? box.maxWidth
                        : width,
                    child: _level(level),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          tr(value.level.description),
          key: const Key('arena-level-description'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.mutedInk,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _level(ArenaLevel level) {
    final selected = level == value.level;
    return Semantics(
      button: true,
      selected: selected,
      label: tr(level.label),
      excludeSemantics: true,
      child: InkWell(
        key: Key('arena-level-${level.name}'),
        borderRadius: BorderRadius.circular(18),
        onTap: onChanged == null
            ? null
            : () => onChanged!(value.copyWith(level: level)),
        child: InkCard(
          color: selected ? arenaLevelColor(level) : AppColors.softWhite,
          borderWidth: selected ? 3 : 2,
          elevation: selected ? 4 : 2,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tr(level.label),
                maxLines: 1,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
      );
}
