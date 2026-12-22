/* RLI Rohingya Phonetic: connection to the RLI Keyboard Hub (the one central backend of every RLI keyboard).
   Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
   What it does, and nothing more:
   1. Word updates: once a day it asks the hub "is there a newer word pack than N?" (sends only the keyboard name and N).
      A pack is used ONLY when its Ed25519 signature matches a key built into this extension (RLI_HUB_KEYS),
      so nobody else can send words. It holds words to add, words to remove, corrections and notices; never code.
   2. Anonymous statistics: at most one "day" message a day and one "active" message per 15 minutes of use.
      Sends: keyboard, extension version, browser name and major version, system name, language and region setting.
      Never sends: anything typed, web addresses, any identifier or account. The hub works out the country from the
      network address for that one message and never stores the address.
   Until the hub is live, RLI_HUB_KEYS is empty and this file sends NOTHING at all.
   The typing itself never uses the network. Same rules as rsk-core pack.rs and the Android app. */
var RLI_HUB = (function () {
  'use strict';
  var BASE = 'https://www.shofialom.com/wp-json/rli-kbd/v1/';
  var FORMAT = 1, MAX_BYTES = 4 * 1024 * 1024, MAX_ENTRIES = 100000, DAY = 86400000, SLOT = 15 * 60000;
  var KEYS = (typeof RLI_HUB_KEYS !== 'undefined' ? RLI_HUB_KEYS : []).filter(function (k) { return /^[A-Za-z0-9+/]{43}=$/.test(k); });

  function b64(s) { var b = atob(s), u = new Uint8Array(b.length); for (var i = 0; i < b.length; i++) u[i] = b.charCodeAt(i); return u; }
  function isLetter(c) { var u = c.codePointAt(0); return u >= 0x10D00 && u <= 0x10D27; }
  /* pack.rs word_ok: one word, or several words with ONE space between them (for example a full name); each word only
     script letters and marks and not starting with a mark; at most 40 characters in all, spaces included */
  function wordOk(w) {
    if (typeof w !== 'string' || !w) return false;
    if (Array.from(w).length > 40) return false;
    return w.split(' ').every(function (part) {
      var a = Array.from(part);
      if (!a.length || a[0].codePointAt(0) >= 0x10D22) return false;
      return a.every(isLetter);
    });
  }
  function str(x) { return typeof x === 'string' ? x : ''; }

  /* Checks the signature, then reads the pack (pack.rs open). Resolves to the pack or null; never throws. */
  function open(text, sig, keyboard) {
    if (!KEYS.length || typeof text !== 'string' || typeof sig !== 'string') return Promise.resolve(null);
    if (new TextEncoder().encode(text).length > MAX_BYTES) return Promise.resolve(null);
    var s;
    try { s = b64(sig.trim()); } catch (e) { return Promise.resolve(null); }
    if (s.length !== 64 || typeof crypto === 'undefined' || !crypto.subtle) return Promise.resolve(null);
    var data = new TextEncoder().encode(text);
    return KEYS.reduce(function (p, k) {
      return p.then(function (ok) {
        if (ok) return true;
        return crypto.subtle.importKey('raw', b64(k), { name: 'Ed25519' }, false, ['verify'])
          .then(function (key) { return crypto.subtle.verify({ name: 'Ed25519' }, key, s, data); })
          .catch(function () { return false; });   /* a browser without Ed25519 simply keeps the built-in words */
      });
    }, Promise.resolve(false)).then(function (ok) {
      if (!ok) return null;
      var r;
      try { r = JSON.parse(text); } catch (e) { return null; }
      if (!r || typeof r !== 'object' || typeof r.format !== 'number' || r.format > FORMAT || r.keyboard !== keyboard) return null;
      if (typeof r.version !== 'number' || r.version < 0 || r.version !== Math.floor(r.version)) return null;
      var add = Array.isArray(r.add) ? r.add : [], rem = Array.isArray(r.remove) ? r.remove : [];
      var fix = Array.isArray(r.fix) ? r.fix : [], no = Array.isArray(r.notices) ? r.notices : [];
      if (add.length > MAX_ENTRIES || rem.length > MAX_ENTRIES || fix.length > MAX_ENTRIES || no.length > 100) return null;
      return {
        version: r.version, keyboard: r.keyboard,
        add: add.filter(wordOk), remove: rem.filter(wordOk),
        /* a correction starts from the one word being typed; it may lead to several words */
        fix: fix.filter(function (f) { return Array.isArray(f) && f.length === 2 && wordOk(f[0]) && f[0].indexOf(' ') < 0 && wordOk(f[1]) && f[0] !== f[1]; }),
        notices: no.filter(function (n) { return n && typeof n === 'object'; }).map(function (n) {
          return { id: str(n.id), title: str(n.title), text: str(n.text), from: str(n.from), until: str(n.until) };
        }).filter(function (n) { return Array.from(n.title).length <= 120 && Array.from(n.text).length <= 600 && n.id.length <= 64; })
      };
    });
  }

  /* Notices to show now (UTC day between from and until), leaving out the ones the person closed. */
  function notices(pack, closed, now) {
    if (!pack) return [];
    var today = new Date(now || Date.now()).toISOString().slice(0, 10);
    return pack.notices.filter(function (n) {
      return (!n.from || n.from <= today) && (!n.until || n.until >= today) && (closed || []).indexOf(n.id) === -1;
    });
  }

  /* What the browser says about itself; no identifier. */
  function about() {
    var ua = (typeof navigator !== 'undefined' && navigator.userAgent) || '', d = typeof navigator !== 'undefined' && navigator.userAgentData;
    var b = '', m = '', os = '';
    if (d && d.brands) {
      var names = d.brands.map(function (x) { return x.brand; });
      ['Microsoft Edge', 'Opera', 'Brave', 'Vivaldi', 'Google Chrome', 'Chromium'].some(function (n) {
        var hit = d.brands.filter(function (x) { return x.brand === n; })[0];
        if (hit) b = n.replace('Microsoft ', '').replace('Google ', '') + ' ' + hit.version;
        return !!hit;
      });
      if (!b && names.length) b = 'Chromium';
      m = d.platform || '';
    }
    var f = ua.match(/Firefox\/(\d+)/); if (f) b = 'Firefox ' + f[1];
    if (!b) { var sf = ua.match(/Version\/(\d+).*Safari\//); if (sf) b = 'Safari ' + sf[1]; }
    if (!m) m = /Windows/.test(ua) ? 'Windows' : /CrOS/.test(ua) ? 'ChromeOS' : /Android/.test(ua) ? 'Android' : /iPhone|iPad/.test(ua) ? 'iOS' : /Mac OS X/.test(ua) ? 'macOS' : /Linux/.test(ua) ? 'Linux' : 'Unknown';
    if (m === 'Chrome OS') m = 'ChromeOS';
    var lang = ((typeof navigator !== 'undefined' && navigator.language) || 'und').split('-');
    return { b: b.slice(0, 24), m: m.slice(0, 40), l: lang[0] || 'und', c: (lang[1] && /^[A-Za-z]{2}$/.test(lang[1])) ? lang[1] : '' };
  }

  /* store: {get(keys, cb), set(obj)} (extension storage). opts: {keyboard, version, consent()} */
  function make(store, opts) {
    var pack = null, ready = null, listeners = [];
    function load() {
      if (ready) return ready;
      ready = new Promise(function (res) {
        store.get(['hubPack', 'hubSig'], function (r) {
          r = r || {};
          open(r.hubPack, r.hubSig, opts.keyboard).then(function (p) { pack = p; res(p); });
        });
      });
      return ready;
    }
    function fetchPack() {
      var have = pack ? pack.version : 0;
      return fetch(BASE + 'data?k=' + encodeURIComponent(opts.keyboard) + '&have=' + have, { cache: 'no-store', credentials: 'omit', redirect: 'error' })
        .then(function (r) { return r.status === 200 ? r.json() : null; })
        .then(function (j) {
          if (!j || typeof j.pack !== 'string' || typeof j.sig !== 'string') return null;
          return open(j.pack, j.sig, opts.keyboard).then(function (p) {
            if (!p || p.version <= have) return null;            /* only ever a newer, signed pack */
            pack = p; ready = Promise.resolve(p);
            store.set({ hubPack: j.pack, hubSig: j.sig });
            listeners.forEach(function (f) { try { f(p); } catch (e) {} });
            return p;
          });
        }).catch(function () { return null; });
    }
    function ping(kind) {
      var a = about();
      var body = { k: kind, p: opts.keyboard, v: opts.version, os: '', m: opts.device || a.m, b: a.b, l: a.l, c: a.c };
      return fetch(BASE + 'ping', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body),
                                    credentials: 'omit', cache: 'no-store', redirect: 'error' }).catch(function () {});
    }
    /* Called when the keyboard is used: daily word check, and the anonymous counters. */
    function touch() {
      if (!KEYS.length) return Promise.resolve();          /* hub not live yet: nothing is sent */
      return load().then(function () {
        return new Promise(function (res) {
          store.get(['hubChecked', 'hubDay', 'hubActive'], function (r) {
            r = r || {};
            var now = Date.now(), day = new Date(now).toISOString().slice(0, 10), jobs = [];
            if (!(now - (r.hubChecked || 0) < DAY && now >= (r.hubChecked || 0))) { store.set({ hubChecked: now }); jobs.push(fetchPack()); }
            var newDay = r.hubDay !== day, active = !(now - (r.hubActive || 0) < SLOT && now >= (r.hubActive || 0));
            if (newDay || active) {
              jobs.push(Promise.resolve(opts.consent ? opts.consent() : true).then(function (yes) {
                if (!yes) return;
                var o = { hubActive: now }; if (newDay) o.hubDay = day; store.set(o);
                return (newDay ? ping('d') : Promise.resolve()).then(function () { return ping('a'); });
              }));
            }
            Promise.all(jobs).then(res, res);
          });
        });
      });
    }
    return {
      load: load, touch: touch, live: KEYS.length > 0,
      pack: function () { return pack; },
      onPack: function (f) { listeners.push(f); },
      notices: function (closed) { return notices(pack, closed); }
    };
  }

  return { make: make, open: open, notices: notices, wordOk: wordOk, about: about, live: KEYS.length > 0 };
})();
if (typeof module !== 'undefined') module.exports = RLI_HUB;
