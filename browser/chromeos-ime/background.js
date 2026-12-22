/* RLI Rohingya Phonetic: ChromeOS input method (Chromebooks). Appears in Settings > Keyboard and inputs.
   Same behaviour as every RLI Rohingya Phonetic keyboard (layout 1.0).
   Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
   Privacy: keys are turned into Rohingya Script on the device; nothing typed is stored, logged or sent.
   Word suggestions: the same word list and rules as the phone apps, shown in ChromeOS's own suggestion window. */
importScripts('rli-data.js', 'rli-engine.js', 'rli-words.js', 'rli-suggest.js', 'rli-hub-keys.js', 'rli-hub.js');
/* Word updates and anonymous counts through the RLI Keyboard Hub (rli-hub.js). Nothing typed is ever sent;
   nothing at all is sent until the hub is live. A signed word pack rebuilds the suggestions with the same rules as the phones. */
var hub = RLI_HUB.make(chrome.storage.local, { keyboard: 'chromeos', version: chrome.runtime.getManifest().version, device: 'Chromebook' });
function usePack(p) { if (p) RLI_SUGGEST = RLI_SUGGEST_MAKE(RLI_WORDS, p); }
hub.onPack(usePack);
hub.load().then(usePack);
var ime = chrome.input.ime;
var ctx = null, rightAlt = false, sur = { text: '', focus: 0 }, extra = '', engine = 'rli_rohingya_phonetic', shown = [], shownCalc = false;
var PLAIN = { password: 1, number: 1, tel: 1, 'null': 1 }; /* email, url and search boxes type like text boxes */

ime.onActivate && ime.onActivate.addListener(function (id) { engine = id; });
ime.onFocus.addListener(function (c) { ctx = c; sur = { text: '', focus: 0 }; extra = ''; hideWords(); hub.touch(); });
ime.onBlur.addListener(function () { hideWords(); ctx = null; });
ime.onDeactivated.addListener(function () { hideWords(); ctx = null; rightAlt = false; });
ime.onSurroundingTextChanged.addListener(function (id, s) { engine = id || engine; sur = s; extra = ''; words(); });

/* ---- word suggestions in the system window: up to 3 words, or the answer of "4+5=" ---- */
function hideWords() {
  shown = [];
  try { ime.setCandidateWindowProperties({ engineID: engine, properties: { visible: false } }); } catch (e) {}
}
function words() {
  if (!ctx || PLAIN[ctx.type] || typeof RLI_SUGGEST === 'undefined' || !RLI_SUGGEST) return hideWords();
  var r = RLI_SUGGEST.bar(before());
  shownCalc = r.calc !== null; shown = shownCalc ? [r.calc] : r.words;
  if (!shown.length) return hideWords();
  try {
    ime.setCandidates({ contextID: ctx.contextID, candidates: shown.map(function (w, i) { return { candidate: shownCalc ? '= ' + w : w, id: i }; }) });
    ime.setCandidateWindowProperties({ engineID: engine, properties: { visible: true, vertical: false, pageSize: 3, cursorVisible: false } });
  } catch (e) {}
}
ime.onCandidateClicked && ime.onCandidateClicked.addListener(function (id, cid) {
  var w = shown[cid];
  if (!ctx || w === undefined) return;
  if (shownCalc) { commit(w).then(words); return; }               /* the answer goes after "=" */
  var n = RLI_SUGGEST.currentWord(before()).length;               /* same as the phones: replace the word, then a space */
  var p = n ? Promise.resolve(ime.deleteSurroundingText({ engineID: engine, contextID: ctx.contextID, offset: -n, length: n })).catch(function () {}) : Promise.resolve();
  p.then(function () { var b = before(); extra = ''; sur = { text: b.slice(0, b.length - n), focus: b.length - n, anchor: b.length - n }; return commit(w + ' '); }).then(words);
});

function before() {
  /* text before the caret, plus what was committed since the system last reported it */
  var f = Math.min(sur.focus, sur.anchor === undefined ? sur.focus : sur.anchor);
  return (sur.text || '').slice(0, f) + extra;
}
function commit(text) {
  if (!ctx || !text) return Promise.resolve();
  extra += text;
  return Promise.resolve(ime.commitText({ contextID: ctx.contextID, text: text })).catch(function () {});
}

ime.onKeyEvent.addListener(function (engineID, k, requestId) {
  if (k.code === 'AltRight') { rightAlt = k.type === 'keydown'; return false; }
  if (k.type !== 'keydown' || !ctx) return false;
  var english = rightAlt || !!k.altgrKey;
  if (k.ctrlKey || (k.altKey && !english)) return false;     /* shortcuts stay the system's */
  var numDigit = /^Numpad[0-9]$/.test(k.code) && /^[0-9]$/.test(k.key);
  var r = RLI.press(k.code, !!k.shiftKey, english, before(), !!PLAIN[ctx.type], numDigit);
  if (!r) return false;
  if (r.pass) {
    if (!r.text) return false;                                 /* Space / Enter go through as usual */
    commit(r.text).then(function () { ime.keyEventHandled(requestId, false); });
    hideWords();
    return undefined;                                          /* answered after the Sakin is in */
  }
  commit(r.text).then(words);
  return true;
});
