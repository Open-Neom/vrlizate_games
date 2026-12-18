/// Android clips a headless visual viewport to the phone's physical screen.
/// Use the manifest's logical dimensions and avoid rendering at panel DPR.
const vrGameViewportScript = r'''
(() => {
  const viewport = window.visualViewport;
  if (!viewport) return;
  try {
    Object.defineProperties(viewport, {
      width: {configurable:true, get:()=>window.innerWidth},
      height: {configurable:true, get:()=>window.innerHeight}
    });
    // One canvas pixel per texture texel, regardless of screen density.
    Object.defineProperty(window,'devicePixelRatio',{configurable:true,value:1});
  } catch (_) {}
})();
''';

/// Android's software WebView snapshot can omit GPU-backed game canvases.
/// Preserve the projected cursor and the same coordinate space as input.
String vrGameCanvasScript(int width, int height) =>
    '''
(() => {
  const root = document.querySelector('flt-glass-pane')?.shadowRoot
    ?? document.getElementById('game');
  if (!root) return null;
  const layers = root.querySelectorAll('canvas');
  if (!layers.length || !innerWidth || !innerHeight) return null;
  const out = window.__vrFrame ??= document.createElement('canvas');
  if (out.width !== $width || out.height !== $height) {
    out.width = $width; out.height = $height;
  }
  const ctx = out.getContext('2d', {alpha:false});
  ctx.setTransform(out.width / innerWidth, 0, 0, out.height / innerHeight, 0, 0);
  ctx.fillStyle = '#10131c';
  ctx.fillRect(0,0,innerWidth,innerHeight);
  let painted = false;
  for (const c of layers) {
    const r = c.getBoundingClientRect();
    if (c.width && c.height && r.width && r.height && c.checkVisibility?.() !== false) {
      ctx.drawImage(c, r.x, r.y, r.width, r.height);
      painted = true;
    }
  }
  if (!painted) return null;
  const cursor = document.getElementById('vrlizate-pointer')?.getBoundingClientRect();
  if (cursor?.width) {
    ctx.beginPath(); ctx.arc(cursor.x+cursor.width/2, cursor.y+cursor.height/2, 7, 0, 2*Math.PI);
    ctx.strokeStyle = '#002b26'; ctx.lineWidth = 5; ctx.stroke();
    ctx.strokeStyle = '#72ffcf'; ctx.lineWidth = 2; ctx.stroke();
  }
  return out.toDataURL('image/jpeg',0.85).split(',')[1];
})()
''';
