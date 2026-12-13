/* Injected by the Flutter app before the game's own scripts. The game file itself stays untouched,
   so a new version of the game can simply replace index.html. */
(() => {
  const send = m => window.BattleApp.postMessage(JSON.stringify(m));

  /* --- speech: Android WebView has no speechSynthesis, the app speaks instead --- */
  let current = null, seq = 0;
  const finish = id => {
    if (!current || current.id !== id) return;
    const u = current.u; current = null;
    if (typeof u.onend === 'function') u.onend();
  };
  window.__ttsDone = finish;
  window.SpeechSynthesisUtterance = function (text) {
    this.text = text; this.lang = 'th-TH'; this.rate = 1; this.pitch = 1; this.volume = 1; this.onend = null; this.onerror = null;
  };
  Object.defineProperty(window, 'speechSynthesis', { configurable: true, value: {
    speak(u) {
      current = { id: ++seq, u };
      send({ type: 'tts', id: seq, text: String(u.text), lang: u.lang, rate: u.rate, pitch: u.pitch });
    },
    cancel() {
      if (!current) return;
      const id = current.id;
      send({ type: 'ttsStop' });
      setTimeout(() => finish(id), 0);
    },
    getVoices: () => []
  } });

  /* --- clipboard --- */
  Object.defineProperty(navigator, 'clipboard', { configurable: true, value: {
    writeText: text => { send({ type: 'copy', text: String(text) }); return Promise.resolve(); }
  } });

  /* --- downloads (backup, template): a WebView cannot save blob: links, hand the bytes to the app --- */
  const CHUNK = 512 * 1024;
  const toBase64 = blob => new Promise((resolve, reject) => {
    const r = new FileReader();
    r.onload = () => resolve(String(r.result).split(',')[1] || '');
    r.onerror = () => reject(r.error);
    r.readAsDataURL(blob);
  });
  let saveSeq = 0;
  async function saveBlob(url, name) {
    const id = ++saveSeq;
    const pending = fetch(url);   // started right away: the game revokes the link a few seconds later
    const blob = await (await pending).blob();
    send({ type: 'saveStart', id, name });
    for (let at = 0; at < blob.size; at += CHUNK) send({ type: 'saveChunk', id, data: await toBase64(blob.slice(at, at + CHUNK)) });
    send({ type: 'saveEnd', id });
  }
  const click = HTMLAnchorElement.prototype.click;
  HTMLAnchorElement.prototype.click = function () {
    if (this.hasAttribute('download') && this.href.startsWith('blob:')) {
      saveBlob(this.href, this.download).catch(() => send({ type: 'saveError' }));
      return;
    }
    return click.call(this);
  };

  /* --- app lifecycle and reload --- */
  window.__appAway = away => { if (typeof awayMode === 'function') awayMode(away); };
  window.__appReload = () => send({ type: 'reload' });

  /* the app is already full screen, and its own page address cannot be opened from a QR code */
  const css = document.createElement('style');
  css.textContent = '#qrBox,#rowFs{display:none!important}';
  document.head.appendChild(css);
})();
