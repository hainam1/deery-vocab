final _clock = Stopwatch()..start();

/// Milliseconds since the first call, which is made as the app starts.
int millisecondsSinceStart() => _clock.elapsedMilliseconds;
