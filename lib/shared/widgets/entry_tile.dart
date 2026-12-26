import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import 'entry_pictures.dart';
import 'ink_card.dart';

/// One of many ways into a feature: a little scene and its name. All tiles of
/// a card share one [ground]; the drawings tell them apart, not the colour.
class EntryTile extends StatefulWidget {
  const EntryTile({
    super.key,
    required this.picture,
    required this.title,
    required this.onTap,
    this.ground = AppColors.paleGold,
    this.semanticLabel,
  });

  final EntryPicture picture;
  final String title;
  final VoidCallback? onTap;
  final Color ground;

  /// When the title alone does not say what a tap does.
  final String? semanticLabel;

  @override
  State<EntryTile> createState() => _EntryTileState();
}

class _EntryTileState extends State<EntryTile> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        enabled: widget.onTap != null,
        label: widget.semanticLabel ?? widget.title,
        onTap: widget.onTap,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: widget.onTap,
          onHighlightChanged: (value) => setState(() => _pressed = value),
          onHover: (value) => setState(() => _hovered = value),
          child: InkCard(
            radius: 16,
            borderWidth: 2,
            elevation: _pressed ? 0 : 3,
            padding: EdgeInsets.zero,
            clip: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 78,
                  decoration: BoxDecoration(
                    color: widget.ground,
                    border: const Border(
                      bottom: BorderSide(color: AppColors.ink, width: 2),
                    ),
                  ),
                  child: AnimatedScale(
                    scale: _pressed || _hovered ? 1.08 : 1,
                    alignment: Alignment.bottomCenter,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    child: widget.picture.widget,
                  ),
                ),
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.fromLTRB(6, 6, 6, 7),
                    child: Text(
                      widget.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Tiles of equal width in rows of equal height.
class EntryGrid extends StatelessWidget {
  const EntryGrid({super.key, required this.columns, required this.tiles});

  final int columns;
  final List<Widget> tiles;

  /// Six tiles fill every row of two, three or six.
  static int columnsFor(BuildContext context, double width) {
    if (width >= 720) return 6;
    // Larger letters need wider tiles.
    final letters = MediaQuery.textScalerOf(context).scale(14) / 14;
    return width >= 310 * letters ? 3 : 2;
  }

  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (var row = 0; row < tiles.length; row += columns)
            Padding(
              padding: EdgeInsets.only(top: row == 0 ? 0 : _gap),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = row; i < row + columns; i++) ...[
                      if (i > row) const SizedBox(width: _gap),
                      Expanded(
                        child: i < tiles.length
                            ? tiles[i]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
}
