// The page inside the PDF tab: draws the pages with pdf.js and reports Ctrl+clicks.
const vscode = acquireVsCodeApi();
const settings = JSON.parse(document.body.dataset.settings);
const pdfjs = await import(settings.engine);
// A worker can't be loaded from another address, so it is started from its text
const worker = await (await fetch(settings.worker)).blob();
pdfjs.GlobalWorkerOptions.workerPort = new Worker(URL.createObjectURL(new Blob([worker], { type: "text/javascript" })), { type: "module" });

const box = document.getElementById("pages");
const note = document.getElementById("note");
const scroller = document.scrollingElement;
const old = vscode.getState() ?? {};
let zoom = old.zoom ?? 0; // 0: automatic, -1: as wide as the window, otherwise the size itself
let pdf, pages = [], scale = 1, generation = 0, noteTimer;

/** A single page, such as a plot, is shown whole. A paper is as wide as the window. Neither gets larger than 125 % by itself. */
function factor() {
  if (zoom > 0) return zoom;
  const { clientWidth, clientHeight } = document.documentElement;
  const wide = (clientWidth - 16) / Math.max(...pages.map((p) => p.size.width));
  return zoom ? wide : Math.min(wide, (1.25 * 96) / 72, pages.length > 1 ? Infinity : (clientHeight - 16) / pages[0].size.height);
}
function say(text, time = 900) {
  note.textContent = text;
  note.style.opacity = 1;
  clearTimeout(noteTimer);
  noteTimer = setTimeout(() => (note.style.opacity = 0), time);
}
/** The place in the document that is at the top of the window: page and fraction of it. */
function position() {
  const i = pages.findIndex((p) => p.box.offsetTop + p.box.offsetHeight > scroller.scrollTop);
  return i < 0 ? { page: 0, part: 0 } : { page: i, part: (scroller.scrollTop - pages[i].box.offsetTop) / pages[i].box.offsetHeight };
}
function goTo({ page, part }) {
  const p = pages[Math.min(page, pages.length - 1)];
  if (p) scroller.scrollTop = p.box.offsetTop + part * p.box.offsetHeight;
}
function remember() { vscode.setState({ zoom, at: position() }); }

/** Give every page its size, and forget pictures of another size. */
function layout(at = position()) {
  scale = factor();
  for (const p of pages) {
    p.box.style.width = `${p.size.width * scale}px`;
    p.box.style.height = `${p.size.height * scale}px`;
    p.box.style.setProperty("--total-scale-factor", scale);
  }
  goTo(at);
  for (const p of pages) if (p.near) draw(p);
}
async function draw(p) {
  const sharp = scale * devicePixelRatio;
  if (p.drawn === sharp) return;
  p.drawn = sharp;
  p.task?.cancel();
  const view = p.page.getViewport({ scale: sharp });
  const canvas = document.createElement("canvas");
  canvas.width = Math.floor(view.width);
  canvas.height = Math.floor(view.height);
  p.task = p.page.render({ canvas, viewport: view });
  try { await p.task.promise; } catch (error) {
    if (error.name !== "RenderingCancelledException") say(`Page ${p.page.pageNumber} can't be drawn: ${error.message}`, 9000);
    return;
  }
  p.canvas?.remove();
  p.canvas = canvas;
  p.box.prepend(canvas);
}
const watch = new IntersectionObserver((entries) => {
  for (const entry of entries) {
    const p = entry.target.of;
    p.near = entry.isIntersecting;
    if (p.near) draw(p);
    else if (p.canvas) { p.canvas.remove(); p.canvas = undefined; p.drawn = 0; } // saves memory in long papers
  }
}, { rootMargin: "120% 0px" });

async function text(p) {
  const layer = document.createElement("div");
  layer.className = "textLayer";
  p.box.append(layer);
  await new pdfjs.TextLayer({ textContentSource: p.page.streamTextContent(), container: layer, viewport: p.size }).render();
  for (const link of await p.page.getAnnotations()) {
    if (link.subtype !== "Link" || !(link.url || link.dest)) continue;
    const [a, b] = p.size.convertToViewportPoint(link.rect[0], link.rect[1]);
    const [c, d] = p.size.convertToViewportPoint(link.rect[2], link.rect[3]);
    const place = document.createElement("a");
    place.className = "link";
    const part = (value, all) => `${(100 * value) / all}%`;
    Object.assign(place.style, { left: part(Math.min(a, c), p.size.width), top: part(Math.min(b, d), p.size.height), width: part(Math.abs(a - c), p.size.width), height: part(Math.abs(b - d), p.size.height) });
    place.title = link.url ?? "";
    place.onclick = (event) => { if (!event.ctrlKey) link.url ? vscode.postMessage({ link: link.url }) : follow(link.dest); };
    p.box.append(place);
  }
}
async function follow(dest) {
  const target = typeof dest === "string" ? await pdf.getDestination(dest) : dest;
  if (!target) return;
  const page = typeof target[0] === "object" ? await pdf.getPageIndex(target[0]) : target[0];
  const top = target[1]?.name === "XYZ" ? target[3] : target[1]?.name === "FitH" ? target[2] : null;
  const { size } = pages[page];
  goTo({ page, part: top == null ? 0 : Math.max(0, (size.convertToViewportPoint(0, top)[1] - 20) / size.height) });
}

async function load(file) {
  const mine = ++generation;
  let next;
  try {
    next = await pdfjs.getDocument({
      url: file, isEvalSupported: false, enableXfa: false,
      cMapUrl: settings.data + "cmaps/", standardFontDataUrl: settings.data + "standard_fonts/", wasmUrl: settings.data + "wasm/",
      useWorkerFetch: false, // The page loads these files, because VS Code lets the worker load nothing. Otherwise PDFs with CMYK colours, so most journals, stay white
    }).promise;
  } catch (error) {
    return say(`This PDF can't be read: ${error.message}`, 9000);
  }
  const all = await Promise.all(Array.from({ length: next.numPages }, (_, i) => next.getPage(i + 1)));
  if (mine !== generation) return next.loadingTask.destroy();
  const first = !pdf;
  const at = first ? old.at ?? { page: 0, part: 0 } : position();
  const before = pdf;
  pdf = next;
  watch.disconnect();
  const fresh = all.map((page) => {
    const p = { page, size: page.getViewport({ scale: 1 }), box: document.createElement("div") };
    p.box.className = "page";
    p.box.of = p;
    return p;
  });
  // Keep the old picture until the new one is drawn, so that a reload doesn't flicker
  fresh.forEach((p, i) => { const last = pages[i]; if (last?.canvas) { p.canvas = last.canvas; p.box.append(last.canvas); } });
  pages = fresh;
  box.replaceChildren(...pages.map((p) => p.box));
  layout(at);
  for (const p of pages) watch.observe(p.box);
  before?.loadingTask.destroy();
  if (first) vscode.postMessage({ ready: true });
  else say("Reloaded");
  for (const p of pages) { // the visible pages first, then the rest, for the search
    if (mine !== generation) return;
    await text(p).catch((error) => console.warn(`Text of page ${p.page.pageNumber}:`, error));
  }
}

function mark({ page, x, y, width: w, height: h }) {
  const p = pages[page - 1];
  if (!p) return;
  const top = p.box.offsetTop + (y - h) * scale;
  if (top < scroller.scrollTop + 40 || top > scroller.scrollTop + innerHeight - 80) scroller.scrollTop = top - innerHeight / 3;
  const light = document.createElement("div");
  light.className = "mark";
  Object.assign(light.style, { left: `${(x * 100) / p.size.width}%`, top: `${((y - h - 2) * 100) / p.size.height}%`, width: `${(Math.max(w, 20) * 100) / p.size.width}%`, height: `${((h + 5) * 100) / p.size.height}%` });
  p.box.append(light);
  setTimeout(() => (light.style.opacity = 0), 900);
  setTimeout(() => light.remove(), 2000);
}
function setZoom(value, y = innerHeight / 2) {
  const before = scale;
  const point = scroller.scrollTop + y;
  zoom = value > 0 ? Math.min(Math.max(value, 0.2), 8) : value;
  layout();
  scroller.scrollTop = (point * scale) / before - y;
  say(zoom > 0 ? `${Math.round((100 * zoom * 72) / 96)} %` : zoom ? "As wide as the window" : "Automatic size");
  remember();
}

addEventListener("message", ({ data }) => {
  if (data.load) load(data.load);
  if (data.place) mark(data.place);
});
addEventListener("click", (event) => {
  const page = event.ctrlKey && event.target.closest?.(".page");
  if (!page) return;
  event.preventDefault();
  const frame = page.getBoundingClientRect();
  vscode.postMessage({ click: { page: pages.indexOf(page.of) + 1, x: (event.clientX - frame.left) / scale, y: (event.clientY - frame.top) / scale } });
});
addEventListener("wheel", (event) => {
  if (!event.ctrlKey) return;
  event.preventDefault();
  setZoom(scale * Math.exp(-event.deltaY / 400), event.clientY);
}, { passive: false });
addEventListener("keydown", (event) => {
  document.body.classList.toggle("jump", event.ctrlKey);
  if (event.ctrlKey && ["+", "=", "-", "0"].includes(event.key)) {
    event.preventDefault();
    event.stopPropagation();
    setZoom(event.key === "0" ? (zoom ? 0 : -1) : scale * (event.key === "-" ? 1 / 1.15 : 1.15));
  }
}, true);
addEventListener("keyup", (event) => document.body.classList.toggle("jump", event.ctrlKey));
let sizing;
addEventListener("resize", () => { clearTimeout(sizing); const at = position(); sizing = setTimeout(() => zoom <= 0 && layout(at), 80); });
let scrolling;
addEventListener("scroll", () => { clearTimeout(scrolling); scrolling = setTimeout(remember, 200); });

load(settings.file);
