// WordLens content script: double-click a word → popup with its meaning.
(() => {
  let host = null;
  let enabled = true;

  chrome.storage.local.get("enabled").then((v) => (enabled = v.enabled !== false));
  chrome.storage.onChanged.addListener((c) => {
    if (c.enabled) { enabled = c.enabled.newValue !== false; if (!enabled) hide(); }
  });

  function cleanWord(text) {
    const w = (text || "").trim().replace(/^[^\p{L}]+|[^\p{L}'-]+$/gu, "");
    if (!w || w.length > 40 || /\s/.test(w) || !/\p{L}/u.test(w)) return null;
    return w;
  }

  function hide() {
    if (host) { host.remove(); host = null; }
  }

  function el(tag, cls, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    return e;
  }

  const STYLE = `
    :host { all: initial; }
    .box {
      position: fixed; z-index: 2147483647; width: 340px; max-height: 320px; overflow-y: auto;
      box-sizing: border-box; padding: 12px 14px; border-radius: 12px;
      font: 13px/1.45 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      background: #ffffff; color: #1d1d1f; border: 1px solid rgba(0,0,0,.12);
      box-shadow: 0 10px 30px rgba(0,0,0,.18);
    }
    @media (prefers-color-scheme: dark) {
      .box { background: #2a2a2c; color: #f2f2f7; border-color: rgba(255,255,255,.14); }
      .dim { color: #a1a1a6 !important; }
      .pos { color: #8ab4ff !important; }
    }
    .word { font-size: 17px; font-weight: 700; margin: 0 6px 0 0; display: inline; }
    .phon { color: #6e6e73; }
    .dim { color: #6e6e73; }
    .pos { margin: 10px 0 2px; font-style: italic; font-weight: 600; color: #2754c5; }
    ol { margin: 0; padding-left: 20px; }
    li { margin: 3px 0; }
    .ex { color: #6e6e73; font-style: italic; }
    .play { cursor: pointer; border: none; background: none; font-size: 15px; padding: 0 4px; }
  `;

  function show(word, x, y) {
    hide();
    host = document.createElement("div");
    const root = host.attachShadow({ mode: "closed" });
    const style = document.createElement("style");
    style.textContent = STYLE;
    const box = el("div", "box");
    box.append(el("div", "word", word), el("div", "dim", "Looking up…"));
    root.append(style, box);
    document.documentElement.appendChild(host);
    place(box, x, y);

    chrome.runtime.sendMessage({ type: "define", word }, (res) => {
      if (!host || !box.isConnected) return;
      box.replaceChildren(...render(word, res));
      place(box, x, y);
    });
  }

  function render(word, res) {
    const out = [];
    const head = el("div");
    head.append(el("div", "word", word));
    if (!res || !res.ok) {
      out.push(head, el("div", "dim", "Couldn't reach the dictionary. Check your connection."));
      return out;
    }
    if (!res.entries.length) {
      out.push(head, el("div", "dim", "No definition found."));
      return out;
    }
    const entry = res.entries[0];
    const phonetic = entry.phonetic || entry.phonetics?.find((p) => p.text)?.text;
    if (phonetic) head.append(el("span", "phon", phonetic));
    const audio = entry.phonetics?.find((p) => p.audio)?.audio;
    if (audio) {
      const b = el("button", "play", "🔊");
      b.title = "Pronounce";
      b.addEventListener("click", () => new Audio(audio).play());
      head.append(b);
    }
    out.push(head);

    for (const e of res.entries) {
      for (const m of e.meanings || []) {
        out.push(el("div", "pos", m.partOfSpeech));
        const ol = el("ol");
        for (const d of (m.definitions || []).slice(0, 3)) {
          const li = el("li", null, d.definition);
          if (d.example) { li.append(el("div", "ex", `“${d.example.replace(/^["“]+|["”]+$/g, "")}”`)); }
          ol.append(li);
        }
        out.push(ol);
      }
    }
    return out;
  }

  function place(box, x, y) {
    const w = box.offsetWidth, h = box.offsetHeight;
    let left = Math.min(Math.max(8, x - 20), window.innerWidth - w - 8);
    let top = y + 18;
    if (top + h > window.innerHeight - 8) top = Math.max(8, y - h - 12);
    box.style.left = left + "px";
    box.style.top = top + "px";
  }

  document.addEventListener("dblclick", (e) => {
    if (!enabled) return;
    const t = e.target;
    if (t && (t.isContentEditable || /^(INPUT|TEXTAREA)$/.test(t.tagName))) return;
    const word = cleanWord(window.getSelection()?.toString());
    if (word) show(word, e.clientX, e.clientY);
  }, true);

  // Clicks/scrolls inside the popup keep it open; anywhere else closes it.
  const outside = (e) => host && !e.composedPath().includes(host);
  document.addEventListener("mousedown", (e) => { if (outside(e)) hide(); }, true);
  document.addEventListener("keydown", (e) => { if (e.key === "Escape") hide(); }, true);
  window.addEventListener("scroll", (e) => { if (outside(e)) hide(); }, true);
})();
