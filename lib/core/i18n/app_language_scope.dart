import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_language_provider.dart';

/// Applies the interface language and follows device language changes.
class AppLanguageScope extends ConsumerStatefulWidget {
  const AppLanguageScope({super.key, required this.builder});

  final Widget Function(BuildContext context, Locale locale) builder;

  @override
  ConsumerState<AppLanguageScope> createState() => _AppLanguageScopeState();
}

class _AppLanguageScopeState extends ConsumerState<AppLanguageScope>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeLocales(List<Locale>? locales) =>
      ref.read(appLanguageProvider.notifier).deviceLocalesChanged();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(appLanguageProvider.select((state) => state.effective),
        (_, __) => _rebuildVisibleText());
    final language =
        ref.watch(appLanguageProvider.select((state) => state.effective));
    // The only place that switches the catalog while the app is running.
    language.activate();
    return widget.builder(context, language.locale);
  }

  /// Text is looked up while building, so every mounted widget has to build
  /// again. This keeps the open page, scroll position and typed text, which
  /// replacing the tree with a new key would throw away.
  void _rebuildVisibleText() {
    void visit(Element element) {
      element
        ..markNeedsBuild()
        ..visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
  }
}
