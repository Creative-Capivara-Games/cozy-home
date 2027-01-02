// The Godot template observes the backing size under canvas resize policy 0.
(() => {
  const root = document.documentElement;
  const canvas = document.getElementById('canvas');
  const rotate = document.createElement('div');
  rotate.id = 'cozy-rotate';
  rotate.setAttribute('role', 'status');
  rotate.hidden = true;
  const viewport = window.visualViewport;
  const events = [];
  let report;
  let previous;
  let pending = false;
  let failed = false;

  const request = root.requestFullscreen || root.webkitRequestFullscreen;
  const exit = document.exitFullscreen || document.webkitExitFullscreen;
  const supported = () => Boolean(request && exit &&
    (document.fullscreenEnabled ?? document.webkitFullscreenEnabled ?? true));
  const fullscreen = () => {
    const element = document.fullscreenElement || document.webkitFullscreenElement;
    return element === root || element === canvas;
  };

  function emit(changing = false) {
    if (report) report(supported(), fullscreen(), failed, changing);
  }

  function updateViewport(force = false) {
    const styles = getComputedStyle(root);
    const inset = edge => Math.max(0, parseFloat(styles.getPropertyValue('--cozy-safe-' + edge)) || 0);
    const visible = viewport && viewport.width > 0 && viewport.height > 0;
    const x = visible ? viewport.offsetLeft : 0;
    const y = visible ? viewport.offsetTop : 0;
    const safeLeft = Math.ceil(Math.max(x, inset('left')));
    const top = Math.ceil(Math.max(y, inset('top')));
    const safeWidth = Math.floor(Math.min(x + (visible ? viewport.width : innerWidth), innerWidth - inset('right'))) - safeLeft;
    const height = Math.floor(Math.min(y + (visible ? viewport.height : innerHeight), innerHeight - inset('bottom'))) - top;
    const width = safeWidth <= height * 0.72 ? safeWidth : Math.floor(height * 9 / 16);
    const left = safeLeft + Math.floor((safeWidth - width) / 2);
    const blocked = matchMedia('(pointer: coarse)').matches && safeWidth > height;
    const ratio = window.devicePixelRatio || 1;
    const next = [left, top, width, height, ratio, blocked].join(',');
    if (width <= 0 || height <= 0 || next === previous) {
      if (force) emit(true);
      return;
    }

    // Cancel before DOM events can release a gesture into new coordinates.
    emit(true);
    previous = next;
    rotate.hidden = !blocked;
    canvas.inert = blocked;
    Object.assign(canvas.style, {
      left: left + 'px', top: top + 'px', width: width + 'px', height: height + 'px',
    });
    const pixelsWide = Math.max(1, Math.floor(width * ratio));
    const pixelsHigh = Math.max(1, Math.floor(height * ratio));
    if (canvas.width !== pixelsWide) canvas.width = pixelsWide;
    if (canvas.height !== pixelsHigh) canvas.height = pixelsHigh;
  }

  function onFullscreenChange() {
    failed = false;
    updateViewport(true);
  }

  function onFullscreenError() {
    failed = true;
    emit();
  }

  function onViewportChange() {
    updateViewport();
  }

  function onLayoutChange() {
    // A quick resize and return can land in one frame with the original
    // canvas bounds. The gesture still crossed a layout change.
    updateViewport(true);
  }

  function listen(target, event, handler) {
    if (target) {
      target.addEventListener(event, handler);
      events.push([target, event, handler]);
    }
  }

  return {
    attach(callback, message) {
      rotate.textContent = message;
      document.body.append(rotate);
      report = callback;
      listen(window, 'resize', onLayoutChange);
      if (screen.orientation?.addEventListener) listen(screen.orientation, 'change', onLayoutChange);
      else listen(window, 'orientationchange', onLayoutChange);
      listen(viewport, 'resize', onViewportChange);
      listen(viewport, 'scroll', onViewportChange);
      listen(document, 'fullscreenchange', onFullscreenChange);
      listen(document, 'webkitfullscreenchange', onFullscreenChange);
      listen(document, 'fullscreenerror', onFullscreenError);
      listen(document, 'webkitfullscreenerror', onFullscreenError);
      updateViewport();
      emit();
    },

    async toggle() {
      if (pending || !supported()) return;
      pending = true;
      failed = false;
      emit();
      try {
        // Call the browser before any await, while the Settings gesture is active.
        if (fullscreen()) await exit.call(document);
        else await request.call(root);
      } catch {
        failed = true;
      } finally {
        pending = false;
        emit();
      }
    },

    detach() {
      report = null;
      rotate.remove();
      canvas.inert = false;
      for (const [target, event, handler] of events) target.removeEventListener(event, handler);
      events.length = 0;
    },
  };
})()
