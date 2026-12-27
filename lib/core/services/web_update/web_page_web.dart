import 'package:web/web.dart' as web;

bool isPageHidden() => web.document.hidden;

/// Straight from the browser: the lifecycle of Flutter starts as "resumed"
/// even in a tab that nobody sees.
Stream<bool> pageHiddenChanges() => const web.EventStreamProvider<web.Event>(
      'visibilitychange',
    ).forTarget(web.document).map((_) => isPageHidden());

/// Loads the page again, but only once for each [build], or a server that
/// still sends the old files would make the tab load for ever. False when that
/// was done before, or when the browser does not let us remember it.
bool reloadPageOnceFor(String build) {
  const key = 'deery_reloaded_for';
  try {
    final storage = web.window.sessionStorage;
    if (storage.getItem(key) == build) return false;
    storage.setItem(key, build);
    if (storage.getItem(key) != build) return false;
  } catch (_) {
    return false;
  }
  reloadPage();
  return true;
}

void reloadPage() => web.window.location.reload();

bool openPage(String url) {
  web.window.open(url, '_blank', 'noopener');
  return true;
}
