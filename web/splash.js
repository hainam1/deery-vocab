// A separate file because the security policy refuses inline scripts.
window.addEventListener('flutter-first-frame', () => {
  document.getElementById('splash')?.remove();
}, { once: true });

// Phones with three or four screen pixels per point would draw two to four
// times as much as with two, for a difference few can see. Runs before Flutter.
if (window.devicePixelRatio > 2 && window.matchMedia('(pointer: coarse)').matches) {
  Object.defineProperty(window, 'devicePixelRatio', { configurable: true, get: () => 2 });
}
