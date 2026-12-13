// The bridge only forwards browser lifecycle and genuine user gestures.
// It does not manipulate the engine's AudioContext or override browser policy.
(() => {
  let report = null;
  let pageActive = true;
  const events = [];
  const visible = () => pageActive && document.visibilityState === 'visible';
  const emitVisibility = () => { if (report) report('visibility', visible()); };
  const gesture = event => {
    if (!report || !visible() || !event.isTrusted || event.repeat) return;
    if (navigator.userActivation && !navigator.userActivation.isActive) return;
    report('gesture', true);
  };
  const listen = (target, type, handler) => {
    target.addEventListener(type, handler, true);
    events.push([target, type, handler]);
  };
  return {
    attach(callback) {
      this.detach();
      report = callback;
      pageActive = true;
      listen(document, 'visibilitychange', emitVisibility);
      listen(window, 'pagehide', () => { pageActive = false; emitVisibility(); });
      listen(window, 'pageshow', () => { pageActive = true; emitVisibility(); });
      // Pointer-up covers touch/pen/mouse after a genuine interaction; click and
      // keydown cover accessibility activation and older browser event paths.
      listen(document, 'pointerup', gesture);
      listen(document, 'touchend', gesture);
      listen(document, 'click', gesture);
      listen(document, 'keydown', gesture);
      emitVisibility();
    },
    detach() {
      report = null;
      for (const [target, type, handler] of events) target.removeEventListener(type, handler, true);
      events.length = 0;
    },
  };
})()
