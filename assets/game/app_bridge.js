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

  /* --- video backgrounds: a WebView paints a grey "play" picture until a video has a frame to show --- */
  const BLANK = 'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7';
  const frames = new Map();   // video address -> promise of its still picture
  let queue = Promise.resolve();   // one at a time: phones only have a few video decoders
  const grabFrame = src => new Promise(resolve => {
    const v = document.createElement('video');
    let done = false;
    const finish = () => {
      if (done) return;
      done = true; clearTimeout(timer);
      let still = null;
      if (v.readyState >= 2 && v.videoWidth) {
        const c = document.createElement('canvas');
        c.width = Math.min(480, v.videoWidth); c.height = Math.round(v.videoHeight * c.width / v.videoWidth);
        c.getContext('2d').drawImage(v, 0, 0, c.width, c.height);
        still = c.toDataURL('image/jpeg', 0.8);
      }
      v.pause(); v.removeAttribute('src'); v.load();
      resolve(still);
    };
    const timer = setTimeout(finish, 8000);
    v.muted = true; v.playsInline = true; v.preload = 'auto';
    v.ontimeupdate = () => { if (v.currentTime > 0.3) finish(); };
    v.onended = finish; v.onerror = finish;
    v.src = src;
    v.play().catch(() => { /* the timeout still ends the wait */ });
  });
  const dress = v => {
    if (v.poster) return;
    v.poster = BLANK;
    const src = v.getAttribute('src');
    if (v.id === 'lbVid' || !src || !src.startsWith('blob:')) return;
    if (!frames.has(src)) { queue = queue.then(() => grabFrame(src)); frames.set(src, queue); }
    frames.get(src).then(still => { if (still) v.poster = still; else frames.delete(src); });
  };
  new MutationObserver(changes => {
    for (const change of changes) for (const n of change.addedNodes) {
      if (n.nodeName === 'VIDEO') dress(n);
      else if (n.querySelectorAll) n.querySelectorAll('video').forEach(dress);
    }
  }).observe(document.documentElement, { childList: true, subtree: true });

  /* --- app lifecycle and reload --- */
  window.__appAway = away => { if (typeof awayMode === 'function') awayMode(away); };
  window.__appReload = () => send({ type: 'reload' });

  const css = document.createElement('style');
  css.textContent = [
    /* the app is already full screen, and its own page address cannot be opened from a QR code */
    '#qrBox,#rowFs{display:none!important}',
    /* popups: two stacked glass blurs stall a phone WebView (blurred screen first, window jumps in later), so no blur here */
    '.lbp,.panel,#sum,.lbp-in,.panel-in,.sum-in{-webkit-backdrop-filter:none!important;backdrop-filter:none!important}',
    '.lbp,.panel{background:rgba(var(--deep-rgb),.64)!important}',
    '.lbp-in,.panel-in,.sum-in{background:rgba(var(--glass-rgb),.94)!important}',
    /* and a short rise + fade that only moves and fades, instead of the big springy zoom */
    '@keyframes appOpen{from{opacity:0;transform:translate3d(0,14px,0)}to{opacity:1;transform:none}}',
    '.lbp-in.pop,.panel:not([hidden]) .panel-in,.sum-in{animation:appOpen .22s cubic-bezier(.2,.8,.2,1)!important}'
  ].join('');
  document.head.appendChild(css);
})();
