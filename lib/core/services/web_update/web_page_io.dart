/// The browser tab around the app; the installed apps have none.
bool isPageHidden() => false;

Stream<bool> pageHiddenChanges() => const Stream.empty();

/// Loads the page again, but only once for each [build]: false when that was
/// done before.
bool reloadPageOnceFor(String build) => false;

void reloadPage() {}

/// The installed apps cannot open a page themselves: false.
bool openPage(String url) => false;
