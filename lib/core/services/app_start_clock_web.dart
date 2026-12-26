import 'package:web/web.dart' as web;

/// Milliseconds since the visitor opened the page, download included.
int millisecondsSinceStart() => web.window.performance.now().round();
