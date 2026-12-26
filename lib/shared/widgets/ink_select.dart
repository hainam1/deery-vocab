import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../../core/utils/search_text.dart';
import '../../features/onboarding/domain/entities/language_country_option.dart';

/// One choice in an [InkSelectField] or a [showInkPicker] list.
class InkOption<T> {
  const InkOption({
    required this.value,
    required this.label,
    this.detail,
    this.flag,
    this.icon,
    this.key,
    this.search = '',
  });

  final T value;

  /// Already translated, like [detail].
  final String label;
  final String? detail;
  final String? flag;
  final IconData? icon;
  final Key? key;

  /// More words the search box finds this choice by.
  final String search;
}

/// Languages with their flag, in the order of [kLanguageCountries].
List<InkOption<String>> languageOptions(Iterable<String> codes) => [
      for (final option in kLanguageCountries)
        if (codes.contains(option.languageCode))
          InkOption(
            value: option.languageCode,
            label: tr(option.languageName),
            flag: option.flag,
          ),
    ];

/// Outlined box that can be tapped, reached with the keyboard and read out as
/// one button. Its text colours are fixed: they never come from the theme,
/// which once put white text on these light boxes.
class InkTapBox extends StatefulWidget {
  const InkTapBox({
    super.key,
    this.tapKey,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
    this.color = AppColors.softWhite,
    this.radius = 14,
    this.elevation = 3,
    this.minHeight = 52,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    this.borderColor = AppColors.ink,
    this.borderWidth = 2.2,
    this.selected,
    this.autofocus = false,
    this.hasError = false,
  });

  /// Key of the part that takes the tap.
  final Key? tapKey;
  final String semanticLabel;

  /// Null greys the box out.
  final VoidCallback? onTap;
  final Widget child;
  final Color color;
  final double radius;
  final double elevation;
  final Color borderColor;
  final double borderWidth;
  final double minHeight;
  final EdgeInsetsGeometry padding;

  /// Only for a choice in a list.
  final bool? selected;
  final bool autofocus;
  final bool hasError;

  static const disabledColor = Color(0xFFEBE6DC);

  @override
  State<InkTapBox> createState() => _InkTapBoxState();
}

class _InkTapBoxState extends State<InkTapBox> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final radius = BorderRadius.circular(widget.radius);
    // Only for people who move with the keyboard, not after a touch.
    final ring = _focused &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            if (widget.elevation > 0)
              BoxShadow(
                color: AppColors.ink,
                offset: Offset(0, widget.elevation),
              ),
          ],
        ),
        child: Material(
          color: enabled ? widget.color : InkTapBox.disabledColor,
          borderRadius: radius,
          child: InkWell(
            key: widget.tapKey,
            borderRadius: radius,
            autofocus: widget.autofocus,
            onTap: widget.onTap,
            onFocusChange: (focused) => setState(() => _focused = focused),
            child: Container(
              constraints: BoxConstraints(minHeight: widget.minHeight),
              padding: widget.padding,
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: widget.hasError
                      ? AppColors.redText
                      : ring
                          ? AppColors.blueText
                          : widget.borderColor,
                  width: ring || widget.hasError ? 3.5 : widget.borderWidth,
                ),
              ),
              child: IconTheme.merge(
                data: IconThemeData(
                  color: enabled ? AppColors.ink : AppColors.mutedInk,
                ),
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    color: enabled ? AppColors.ink : AppColors.mutedInk,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: 1,
                    heightFactor: 1,
                    child: widget.child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app's drop-down: shows the choice and opens [showInkPicker].
class InkSelectField<T> extends StatelessWidget {
  const InkSelectField({
    super.key,
    this.fieldKey,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.labelSize = 14,
    this.errorText,
  });

  /// Key of the part that takes the tap.
  final Key? fieldKey;

  /// Above the field, and the title of the list.
  final String label;
  final List<InkOption<T>> options;
  final T? value;

  /// Null while the choice cannot be changed.
  final ValueChanged<T>? onChanged;
  final double labelSize;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final chosen = options.where((option) => option.value == value).firstOrNull;
    final text = chosen?.label ?? tr('Chưa thiết lập');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Nunito',
              color: AppColors.ink,
              fontSize: labelSize,
              height: 1.3,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 7),
        InkTapBox(
          tapKey: fieldKey,
          semanticLabel: '$label, $text',
          hasError: errorText != null,
          onTap: onChanged == null
              ? null
              : () async {
                  final picked = await showInkPicker<T>(
                    context,
                    title: label,
                    options: options,
                    selected: value,
                  );
                  if (picked != null) onChanged!(picked);
                },
          child: Row(
            children: [
              if (chosen?.icon case final icon?) ...[
                Icon(icon, size: 24),
                const SizedBox(width: 10),
              ],
              if (chosen?.flag case final flag?) ...[
                Text(flag, style: const TextStyle(fontSize: 22, height: 1.2)),
                const SizedBox(width: 10),
              ],
              Expanded(child: Text(text)),
              const SizedBox(width: 6),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 28),
            ],
          ),
        ),
        if (errorText case final error?) ...[
          const SizedBox(height: 7),
          Text(
            error,
            style: const TextStyle(
              fontFamily: 'Nunito',
              color: AppColors.redText,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }
}

/// Lets the person pick one of [options]; null when they close the list.
Future<T?> showInkPicker<T>(
  BuildContext context, {
  required String title,
  required List<InkOption<T>> options,
  required T? selected,
  String? searchHint,
  String keyPrefix = 'ink-picker',
}) =>
    showDialog<T>(
      context: context,
      builder: (_) => _InkPickerDialog<T>(
        title: title,
        options: options,
        selected: selected,
        searchHint: searchHint,
        keyPrefix: keyPrefix,
      ),
    );

class _InkPickerDialog<T> extends StatefulWidget {
  const _InkPickerDialog({
    required this.title,
    required this.options,
    required this.selected,
    required this.searchHint,
    required this.keyPrefix,
  });

  final String title;
  final List<InkOption<T>> options;
  final T? selected;
  final String? searchHint;
  final String keyPrefix;

  @override
  State<_InkPickerDialog<T>> createState() => _InkPickerDialogState<T>();
}

class _InkPickerDialogState<T> extends State<_InkPickerDialog<T>> {
  final _scroll = ScrollController();
  final _query = TextEditingController();
  final _selectedRow = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _selectedRow.currentContext;
      if (row != null) Scrollable.ensureVisible(row, alignment: .5);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _query.dispose();
    super.dispose();
  }

  List<InkOption<T>> get _found {
    final query = foldSearchText(_query.text.trim());
    if (query.isEmpty) return widget.options;
    return [
      for (final option in widget.options)
        if (foldSearchText(
                '${option.label} ${option.detail ?? ''} ${option.search}')
            .contains(query))
          option,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final found = _found;
    final list = found.isEmpty
        ? Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              tr('Không tìm thấy quốc gia phù hợp.'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.mutedInk,
              ),
            ),
          )
        : ScrollConfiguration(
            // The bar below is the only one, also on a computer.
            behavior:
                ScrollConfiguration.of(context).copyWith(scrollbars: false),
            child: Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              child: SingleChildScrollView(
                key: Key('${widget.keyPrefix}-list'),
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(10, 2, 10, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, option) in found.indexed) ...[
                      if (index > 0) const SizedBox(height: 2),
                      _row(context, option),
                    ],
                  ],
                ),
              ),
            ),
          );
    return Dialog(
      key: Key('${widget.keyPrefix}-dialog'),
      backgroundColor: AppColors.softWhite,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      clipBehavior: Clip.none,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(22)),
      ),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 640),
        decoration: BoxDecoration(
          color: AppColors.softWhite,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.ink, width: 2.8),
          boxShadow: const [
            BoxShadow(color: AppColors.ink, offset: Offset(4, 5)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      namesRoute: true,
                      child: Text(
                        widget.title,
                        style: const TextStyle(
                          fontFamily: 'Nunito',
                          color: AppColors.ink,
                          fontSize: 19,
                          height: 1.2,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: Key('${widget.keyPrefix}-close'),
                    tooltip: tr('Đóng'),
                    color: AppColors.ink,
                    constraints:
                        const BoxConstraints.tightFor(width: 48, height: 48),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            if (widget.searchHint case final hint?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: TextField(
                  key: Key('${widget.keyPrefix}-search'),
                  controller: _query,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    hintText: hint,
                    filled: true,
                    fillColor: AppColors.cream,
                    prefixIcon:
                        const Icon(Icons.search_rounded, color: AppColors.ink),
                    suffixIcon: _query.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: tr('Xóa tìm kiếm'),
                            color: AppColors.ink,
                            onPressed: () => setState(_query.clear),
                            icon: const Icon(Icons.clear_rounded),
                          ),
                  ),
                ),
              ),
            // A searched list keeps its height while it gets shorter.
            if (widget.searchHint == null)
              Flexible(child: list)
            else
              Expanded(child: list),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, InkOption<T> option) {
    final selected = option.value == widget.selected;
    return KeyedSubtree(
      key: selected ? _selectedRow : null,
      child: InkTapBox(
        tapKey: option.key,
        semanticLabel: [option.label, option.detail].nonNulls.join(', '),
        selected: selected,
        autofocus: selected,
        // One frame around the list is enough: only the choice stands out.
        color: selected ? AppColors.paleGold : AppColors.softWhite,
        borderColor: selected ? AppColors.ink : Colors.transparent,
        borderWidth: 1.6,
        elevation: 0,
        onTap: () => Navigator.pop(context, option.value),
        child: Row(
          children: [
            if (option.icon case final icon?) ...[
              Icon(icon, size: 26),
              const SizedBox(width: 14),
            ],
            if (option.flag case final flag?) ...[
              Text(flag, style: const TextStyle(fontSize: 24, height: 1.2)),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(option.label),
                  if (option.detail case final detail?)
                    Text(
                      detail,
                      style: const TextStyle(
                        color: AppColors.mutedInk,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            if (selected) const Icon(Icons.check_circle_rounded, size: 26),
          ],
        ),
      ),
    );
  }
}
