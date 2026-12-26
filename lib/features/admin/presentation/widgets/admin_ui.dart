import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../core/utils/format_bytes.dart';
import '../../data/admin_data.dart';

/// Quieter than the learning app on purpose: these pages are read for a long
/// time, so colour is kept for the data and for what needs attention.
abstract final class AdminColors {
  static const canvas = Color(0xFFF6F3EC);
  static const card = Color(0xFFFFFFFF);
  static const line = Color(0xFFE4DED1);
  static const rail = Color(0xFF241F1B);
  static const muted = Color(0xFF5F5A52);

  // Data colours in a fixed order, checked for colour-blind readers.
  static const blue = Color(0xFF257DE0);
  static const orange = Color(0xFFF47230);
  static const aqua = Color(0xFF00B894);
  static const red = Color(0xFFEC4647);

  // States, always next to an icon or a word.
  static const good = Color(0xFF1B7F3B);
  static const warning = Color(0xFF9A5B00);
  static const critical = Color(0xFFB3261E);
}

/// `12.345`, or `12.3` with [decimals].
String groupedNumber(num value, {int decimals = 0}) {
  final parts = value.abs().toStringAsFixed(decimals).split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (match) => '${match[1]}.',
  );
  final sign = value < 0 && parts.any((p) => p.contains(RegExp('[1-9]')));
  return '${sign ? '−' : ''}$whole${decimals > 0 ? ',${parts[1]}' : ''}';
}

/// `850 ms` or `3,2 giây`.
String durationText(num? milliseconds) {
  if (milliseconds == null) return '–';
  if (milliseconds < 1) return '< 1 ms';
  return milliseconds < 1000
      ? '${milliseconds.round()} ms'
      : tr('{0} giây', [groupedNumber(milliseconds / 1000, decimals: 1)]);
}

/// `24,3 MB`, with the same decimal comma as the other numbers here.
String bytesText(num bytes) =>
    formatBytes(bytes.round()).replaceFirst('.', ',');

String percentText(num part, num whole) =>
    whole == 0 ? '–' : '${groupedNumber(100 * part / whole, decimals: 1)}%';

/// "5 phút trước", for lists where the exact minute does not matter.
String agoText(DateTime? time) {
  if (time == null) return tr('Chưa có');
  final gone = DateTime.now().difference(time);
  if (gone.inMinutes < 1) return tr('Vừa xong');
  if (gone.inHours < 1) return tr('{0} phút trước', [gone.inMinutes]);
  if (gone.inDays < 1) return tr('{0} giờ trước', [gone.inHours]);
  return tr('{0} ngày trước', [gone.inDays]);
}

/// "12 phút", "2 giờ 5 phút", "3 ngày".
String spanText(int seconds) {
  final span = Duration(seconds: seconds);
  if (span.inMinutes < 1) return tr('dưới 1 phút');
  if (span.inHours < 1) return tr('{0} phút', [span.inMinutes]);
  if (span.inDays < 1) {
    return tr('{0} giờ {1} phút', [span.inHours, span.inMinutes % 60]);
  }
  return tr('{0} ngày', [span.inDays]);
}

abstract final class AdminText {
  static const title = TextStyle(
    color: AppColors.ink,
    fontSize: 16,
    fontWeight: FontWeight.w800,
  );
  static const body = TextStyle(
    color: AppColors.ink,
    fontSize: 14,
    height: 1.4,
    fontWeight: FontWeight.w600,
  );
  static const muted = TextStyle(
    color: AdminColors.muted,
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w600,
  );
  static const figure = TextStyle(
    color: AppColors.ink,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

class AdminCard extends StatelessWidget {
  const AdminCard({
    super.key,
    this.title,
    this.note,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final String? title;
  final String? note;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: AdminColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AdminColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title != null) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(title!, style: AdminText.title),
                        ),
                        if (note != null) Text(note!, style: AdminText.muted),
                      ],
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
              const SizedBox(height: 14),
            ],
            child,
          ],
        ),
      );
}

/// Cards side by side while each keeps [minWidth], else below each other.
class AdminGrid extends StatelessWidget {
  const AdminGrid({
    super.key,
    required this.children,
    this.minWidth = 380,
    this.maxColumns = 2,
  }) : _sameHeight = false;

  /// Small tiles of one height. They may not hold a [LayoutBuilder].
  const AdminGrid.tiles({super.key, required this.children})
      : minWidth = 140,
        maxColumns = 6,
        _sameHeight = true;

  static const gap = 14.0;

  final List<Widget> children;
  final double minWidth;
  final int maxColumns;
  final bool _sameHeight;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final columns = ((box.maxWidth + gap) / (minWidth + gap))
              .floor()
              .clamp(1, min<int>(maxColumns, children.length));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var row = 0; row < children.length; row += columns) ...[
                if (row > 0) const SizedBox(height: gap),
                if (_sameHeight)
                  IntrinsicHeight(child: _row(row, columns))
                else
                  _row(row, columns),
              ],
            ],
          );
        },
      );

  Widget _row(int start, int columns) => Row(
        crossAxisAlignment:
            _sameHeight ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
        children: [
          for (var i = start; i < start + columns; i++) ...[
            if (i > start) const SizedBox(width: gap),
            Expanded(
              child:
                  i < children.length ? children[i] : const SizedBox.shrink(),
            ),
          ],
        ],
      );
}

/// One headline number, with the change against the period before.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.now,
    this.before,
    this.note,
    this.onTap,
    this.alert = false,
  });

  final String label;
  final String value;

  /// Both set: shows how much the number moved.
  final num? now;
  final num? before;
  final String? note;
  final VoidCallback? onTap;

  /// Something here waits for the admin.
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final change = _change();
    final line = note ?? change?.$2;
    return Material(
      color: alert ? const Color(0xFFFFF4DC) : AdminColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: alert ? const Color(0xFFE0B354) : AdminColors.line,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AdminText.muted),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 28,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (line != null) ...[
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (note == null && change?.$1 != null) ...[
                      Icon(change!.$1, size: 17, color: AdminColors.muted),
                      const SizedBox(width: 4),
                    ],
                    Expanded(child: Text(line, style: AdminText.muted)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  (IconData?, String)? _change() {
    final now = this.now, before = this.before;
    if (now == null || before == null) return null;
    if (before == 0) return now == 0 ? null : (null, tr('Kỳ trước chưa có'));
    final percent = (100 * (now - before) / before).round();
    if (percent == 0) return (null, tr('Bằng kỳ trước'));
    return percent > 0
        ? (
            Icons.trending_up_rounded,
            tr('Tăng {0}% so với kỳ trước', [percent]),
          )
        : (
            Icons.trending_down_rounded,
            tr('Giảm {0}% so với kỳ trước', [-percent]),
          );
  }
}

/// A state in words, with an icon so it never depends on colour alone.
class StateLabel extends StatelessWidget {
  const StateLabel.good(this.label, {super.key})
      : icon = Icons.check_circle_rounded,
        color = AdminColors.good;
  const StateLabel.warning(this.label, {super.key})
      : icon = Icons.error_rounded,
        color = AdminColors.warning;
  const StateLabel.critical(this.label, {super.key})
      : icon = Icons.cancel_rounded,
        color = AdminColors.critical;
  const StateLabel.quiet(this.label, {super.key})
      : icon = Icons.remove_circle_outline_rounded,
        color = AdminColors.muted;

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: AdminText.muted.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      );
}

class AdminButton extends StatelessWidget {
  const AdminButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 16),
      ),
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? AdminColors.line
            : primary
                ? AppColors.ink
                : AdminColors.card,
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? AdminColors.muted
            : primary
                ? Colors.white
                : AppColors.ink,
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: primary ? Colors.transparent : const Color(0xFFCFC7B6),
          ),
        ),
      ),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(
          fontFamily: 'Nunito',
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    return icon == null
        ? TextButton(onPressed: onPressed, style: style, child: Text(label))
        : TextButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(icon, size: 18),
            label: Text(label),
          );
  }
}

/// A choice of a few values on one line.
class AdminChoice<T> extends StatelessWidget {
  const AdminChoice({
    super.key,
    required this.values,
    required this.selected,
    required this.onChanged,
  });

  final Map<T, String> values;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final MapEntry(key: value, value: label) in values.entries)
            Semantics(
              selected: value == selected,
              button: true,
              child: Material(
                color: value == selected ? AppColors.ink : AdminColors.card,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: value == selected
                        ? AppColors.ink
                        : const Color(0xFFCFC7B6),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: value == selected ? null : () => onChanged(value),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 40),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Align(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(
                          label,
                          style: AdminText.muted.copyWith(
                            color: value == selected
                                ? Colors.white
                                : AppColors.ink,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}

InputDecoration adminInput({
  required String label,
  String? hint,
  IconData? icon,
}) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: icon == null ? null : Icon(icon, size: 20),
    isDense: true,
    filled: true,
    fillColor: AdminColors.card,
    labelStyle: AdminText.muted,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: border(const Color(0xFFCFC7B6)),
    enabledBorder: border(const Color(0xFFCFC7B6)),
    focusedBorder: border(AdminColors.blue, 2),
    errorBorder: border(AdminColors.critical),
    focusedErrorBorder: border(AdminColors.critical, 2),
    errorMaxLines: 3,
  );
}

class AdminMessage extends StatelessWidget {
  const AdminMessage(this.text, {super.key, this.icon, this.action});

  final String text;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon ?? Icons.inbox_rounded,
              size: 34,
              color: AdminColors.muted,
            ),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center, style: AdminText.muted),
            if (action != null) ...[const SizedBox(height: 12), action!],
          ],
        ),
      );
}

/// Reads [query] and keeps the last answer on screen, dimmed, while the next
/// one loads, so the page does not jump.
class AdminLoader extends ConsumerStatefulWidget {
  const AdminLoader({
    super.key,
    required this.query,
    required this.builder,
    this.dimWhileLoading = true,
  });

  final AdminQuery query;
  final Widget Function(BuildContext context, AdminJson data) builder;

  /// Off for a page that asks again by itself.
  final bool dimWhileLoading;

  @override
  ConsumerState<AdminLoader> createState() => _AdminLoaderState();
}

class _AdminLoaderState extends ConsumerState<AdminLoader> {
  AdminJson? _shown;

  @override
  void didUpdateWidget(AdminLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query.name != widget.query.name) _shown = null;
  }

  @override
  Widget build(BuildContext context) {
    final answer = ref.watch(adminDataProvider(widget.query));
    final failed = answer.hasError && !answer.isLoading;
    if (!answer.hasError && answer.hasValue) _shown = answer.requireValue;
    final shown = _shown;
    if (failed) {
      return AdminMessage(
        adminErrorMessage(answer.error!),
        icon: Icons.cloud_off_rounded,
        action: AdminButton(
          label: tr('Thử lại'),
          onPressed: () => ref.invalidate(adminDataProvider(widget.query)),
        ),
      );
    }
    if (shown == null) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return AnimatedOpacity(
      opacity: answer.isLoading && widget.dimWhileLoading ? .5 : 1,
      duration: const Duration(milliseconds: 150),
      child: widget.builder(context, shown),
    );
  }
}

/// "26–50 trong 120" with arrows. Pages hold 25 lines.
class AdminPager extends StatelessWidget {
  const AdminPager({
    super.key,
    required this.page,
    required this.total,
    required this.onChanged,
  });

  static const size = 25;

  final int page;
  final int total;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    // The last line of this page is gone, for example marked as done.
    if (page > 0 && page * size >= total) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) onChanged(total == 0 ? 0 : (total - 1) ~/ size);
      });
    }
    if (total <= size) return const SizedBox.shrink();
    final last = (page + 1) * size;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            tr('{0}–{1} trong {2}', [
              page * size + 1,
              last > total ? total : last,
              groupedNumber(total),
            ]),
            style: AdminText.muted,
          ),
          IconButton(
            tooltip: tr('Trang trước'),
            onPressed: page == 0 ? null : () => onChanged(page - 1),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          IconButton(
            tooltip: tr('Trang sau'),
            onPressed: last >= total ? null : () => onChanged(page + 1),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

/// A column of an [AdminTable]. Numbers are right-aligned.
class AdminColumn {
  const AdminColumn(this.label, {this.flex = 1, this.isNumber = false});

  final String label;
  final int flex;
  final bool isNumber;
}

/// Lines with columns when there is room; on a phone each line becomes a
/// block with the names of its values.
class AdminTable extends StatelessWidget {
  const AdminTable({
    super.key,
    required this.columns,
    required this.rows,
    this.onTap,
    this.minWidth = 620,
  });

  final List<AdminColumn> columns;
  final List<List<Widget>> rows;
  final ValueChanged<int>? onTap;
  final double minWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= minWidth;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (wide)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: _line([
                    for (final column in columns)
                      Text(column.label, style: AdminText.muted),
                  ]),
                ),
              for (final (index, row) in rows.indexed)
                DecoratedBox(
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: AdminColors.line)),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: onTap == null ? null : () => onTap!(index),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        child: wide ? _line(row) : _block(row),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      );

  Widget _line(List<Widget> cells) => Row(
        children: [
          for (final (index, cell) in cells.indexed)
            Expanded(
              flex: columns[index].flex,
              child: Padding(
                padding: EdgeInsets.only(left: index == 0 ? 0 : 12),
                child: Align(
                  alignment: columns[index].isNumber
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: DefaultTextStyle.merge(
                    style: AdminText.figure,
                    child: cell,
                  ),
                ),
              ),
            ),
        ],
      );

  Widget _block(List<Widget> cells) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DefaultTextStyle.merge(style: AdminText.figure, child: cells.first),
          for (var i = 1; i < cells.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _named(cells, i)),
                  const SizedBox(width: 18),
                  Expanded(
                    child: i + 1 < cells.length
                        ? _named(cells, i + 1)
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
        ],
      );

  Widget _named(List<Widget> cells, int index) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (columns[index].label.isNotEmpty)
            Text(columns[index].label, style: AdminText.muted),
          Align(
            alignment: Alignment.centerLeft,
            child: DefaultTextStyle.merge(
              style: AdminText.figure,
              child: cells[index],
            ),
          ),
        ],
      );
}
