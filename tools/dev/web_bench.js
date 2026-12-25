// Times a web build from inside its page (tools/web_test.sh puts it in the t-*.html pages).
// In the console: await bench(4000) -> game ms, graphics chip ms and draw calls per frame.
// Frames per second depend on what else the computer is doing; these mostly don't.
(() => {
  const js = [], gpu = [], waiting = [];
  let gl = null, ext = null, draws = 0;
  const get = HTMLCanvasElement.prototype.getContext;
  HTMLCanvasElement.prototype.getContext = function (kind, ...rest) {
    const c = get.call(this, kind, ...rest);
    if (kind === 'webgl2' && c && !gl) {
      gl = c;
      ext = gl.getExtension('EXT_disjoint_timer_query_webgl2');
    }
    return c;
  };
  for (const k of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements']) {
    const f = WebGL2RenderingContext.prototype[k];
    WebGL2RenderingContext.prototype[k] = function (...a) { draws++; return f.apply(this, a); };
  }
  const raf = window.requestAnimationFrame.bind(window);
  window.requestAnimationFrame = (f) => raf((t) => {
    let q = null;
    if (ext && waiting.length < 8) { q = gl.createQuery(); gl.beginQuery(ext.TIME_ELAPSED_EXT, q); }
    const a = performance.now();
    f(t);
    js.push(performance.now() - a);
    if (q) { gl.endQuery(ext.TIME_ELAPSED_EXT); waiting.push(q); }
    while (waiting.length && gl.getQueryParameter(waiting[0], gl.QUERY_RESULT_AVAILABLE)) {
      const p = waiting.shift();
      gpu.push(gl.getQueryParameter(p, gl.QUERY_RESULT) / 1e6);
      gl.deleteQuery(p);
    }
  });
  const mid = (a, k) => { const s = [...a].sort((x, y) => x - y); return s.length ? +s[Math.floor(s.length * k)].toFixed(1) : null; };
  window.bench = async (ms) => {
    js.length = gpu.length = draws = 0;
    const t = performance.now();
    await new Promise((r) => setTimeout(r, ms));
    const n = js.length;
    return { fps: Math.round((n * 1000) / (performance.now() - t)), game: mid(js, 0.5), gpu: mid(gpu, 0.5), gpuWorst: mid(gpu, 0.95), draws: Math.round(draws / n) };
  };
})();
