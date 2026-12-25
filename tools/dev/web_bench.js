// Times a web build from inside its page (tools/web_test.sh puts it in the t-*.html pages).
// In the console: await bench(120) -> what a frame costs, over that many frames.
//   game: ms of the game's own work; frame: ms with the graphics chip finished too; draws.
// It runs the frames itself, one straight after another, and waits for the chip each time, so it
// works in a hidden tab (where browsers all but stop a page) and has no 60-a-second ceiling.
(() => {
  let gl = null, draws = 0, next = null, native = 0, own = false;
  const get = HTMLCanvasElement.prototype.getContext;
  HTMLCanvasElement.prototype.getContext = function (kind, ...rest) {
    const c = get.call(this, kind, ...rest);
    if (kind === 'webgl2' && c && !gl) gl = c;
    return c;
  };
  for (const k of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements']) {
    const f = WebGL2RenderingContext.prototype[k];
    WebGL2RenderingContext.prototype[k] = function (...a) { draws++; return f.apply(this, a); };
  }
  const raf = window.requestAnimationFrame.bind(window);
  const run = (t) => { const f = next; next = null; if (f) f(t); };
  window.requestAnimationFrame = (f) => {
    next = f;
    if (!own) raf((t) => { if (!own) run(t); });
    return ++native;
  };
  const breath = () => new Promise((r) => { const c = new MessageChannel(); c.port1.onmessage = r; c.port2.postMessage(0); });
  const mid = (a, k) => +[...a].sort((x, y) => x - y)[Math.floor(a.length * k)].toFixed(1);
  const px = new Uint8Array(4);
  window.bench = async (frames = 120) => {
    own = true;
    const game = [], whole = [];
    for (let i = 0; i < frames + 20; i++) {
      if (i === 20) { game.length = whole.length = draws = 0; }
      const a = performance.now();
      run(a);
      game.push(performance.now() - a);
      gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px);
      whole.push(performance.now() - a);
      await breath();
    }
    own = false;
    const f = next;
    if (f) window.requestAnimationFrame(f);
    return { game: mid(game, 0.5), frame: mid(whole, 0.5), worst: mid(whole, 0.95), draws: Math.round(draws / frames) };
  };
})();
