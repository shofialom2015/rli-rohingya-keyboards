/* RLI Rohingya Phonetic: ON/OFF switch for the browser extension (toolbar popup, Alt+Shift+K; Control+Shift+K on a Mac).
   Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
   Nothing typed ever reaches this file: it only hands the word list
   (the one word list shared by every RLI keyboard) and the suggestion font to the pages, where suggestions are worked out.
   Word updates and anonymous counts through the RLI Keyboard Hub (rli-hub.js; nothing is sent until the hub is live). */
if (typeof importScripts === 'function' && typeof RLI_WORDS === 'undefined') importScripts('rli-words.js', 'rli-target.js', 'rli-hub-keys.js', 'rli-hub.js'); /* Chrome service worker */
var api = (typeof chrome !== 'undefined' && chrome.storage) ? chrome : browser; /* chrome.* keeps callbacks in Chrome, Edge, Firefox and Safari */
var act = api.action || api.browserAction;

function show(on) {
  act.setBadgeText({ text: on ? 'ON' : '' });
  if (act.setBadgeBackgroundColor) act.setBadgeBackgroundColor({ color: '#0B6623' });
  act.setTitle({ title: on ? 'RLI Rohingya Phonetic: ON (Alt+Shift+K to turn off)' : 'RLI Rohingya Phonetic: OFF (Alt+Shift+K to turn on)' });
}
function read(cb) { api.storage.local.get('on', function (r) { cb(!!(r && r.on)); }); }
function set(on) { api.storage.local.set({ on: on }); show(on); }

api.storage.onChanged.addListener(function (c) { if (c.on) show(!!c.on.newValue); });
api.commands.onCommand.addListener(function (cmd) { if (cmd === 'toggle-rli') read(function (on) { set(!on); }); });
api.runtime.onStartup && api.runtime.onStartup.addListener(function () { read(show); hub.touch(); });

/* word list + font for the suggestion bar, asked for once by each page that needs it */
var fontB64 = null;
function font(cb) {
  if (fontB64 !== null) return cb(fontB64);
  try {
    fetch(api.runtime.getURL('fonts/RLISans-Regular.woff2')).then(function (r) { return r.arrayBuffer(); }).then(function (b) {
      var u = new Uint8Array(b), s = '';
      for (var i = 0; i < u.length; i += 0x8000) s += String.fromCharCode.apply(null, u.subarray(i, i + 0x8000));
      fontB64 = btoa(s); cb(fontB64);
    }).catch(function () { fontB64 = ''; cb(''); });
  } catch (e) { fontB64 = ''; cb(''); }
}
/* RLI Keyboard Hub: signed word packs (words to add, remove, correct) and notices for the popup */
var hub = RLI_HUB.make(api.storage.local, {
  keyboard: RLI_TARGET, version: api.runtime.getManifest().version, device: '',
  consent: function () {
    /* Firefox asks the person at install (technical data + location are optional there); other browsers: store disclosure */
    if (RLI_TARGET !== 'firefox' || !api.permissions || !api.permissions.contains) return true;
    return new Promise(function (res) {
      try {
        var p = api.permissions.contains({ data_collection: ['technicalAndInteraction', 'locationInfo'] }, res);
        if (p && p.then) p.then(res, function () { res(false); });
      } catch (e) { res(false); }
    });
  }
});
api.runtime.onMessage.addListener(function (m, sender, reply) {
  if (!m) return;
  if (m.rli === 'words') {
    hub.load().then(function (p) {
      font(function (f) { reply({ words: RLI_WORDS, font: f, pack: p }); });
      hub.touch();
    });
    return true;
  }
  if (m.rli === 'notices') {
    hub.load().then(function () {
      api.storage.local.get('hubClosed', function (r) { reply({ notices: hub.notices((r && r.hubClosed) || []) }); });
    });
    return true;
  }
  if (m.rli === 'close-notice' && typeof m.id === 'string') {
    api.storage.local.get('hubClosed', function (r) {
      var c = ((r && r.hubClosed) || []).filter(function (x) { return x !== m.id; }).slice(-200);
      c.push(m.id); api.storage.local.set({ hubClosed: c }); reply({ ok: true });
    });
    return true;
  }
});
/* These listeners stay at the top level: Chrome stops this worker when idle and runs the file again when it is needed. */
api.runtime.onInstalled.addListener(function () {
  read(show);
  /* make the keyboard work at once in tabs that were already open */
  if (!api.scripting) return;
  api.tabs.query({}, function (tabs) {
    (tabs || []).forEach(function (t) {
      if (!t.id || !/^(https?|file):/.test(t.url || '')) return;
      try {
        var p = api.scripting.executeScript({ target: { tabId: t.id, allFrames: true }, files: ['rli-data.js', 'rli-engine.js', 'rli-suggest.js', 'content.js'] });
        if (p && p.catch) p.catch(function () {});
      } catch (e) {}
    });
  });
});
read(show);
