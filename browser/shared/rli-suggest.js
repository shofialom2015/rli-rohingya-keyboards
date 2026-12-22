/* RLI Rohingya Phonetic: word suggestions and the arithmetic answer, the SAME rules as the phone apps
   (Android and iPhone engine rsk-core: suggest.rs and calc.rs).
   Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
   The word list (RLI_WORDS, the phone apps' list) comes from rli-words.js or is passed to RLI_SUGGEST_MAKE.
   Rules: the word being typed = the run of Rohingya Script letters (U+10D00 to U+10D27) before the caret;
   marks (Sakin, Nakhon Na, Harbhai, Tela, Taana, Thossi, U+10D22 to U+10D27) are ignored when matching;
   words with the same letters come first, then longer words, each group in word-list order (best first);
   words that put Nakhon Na on the vowel carrier are left out. "4+5=" offers "= 9" instead of words. */
function RLI_SUGGEST_MAKE(LIST, PACK) {
  'use strict';
  function cps(s) { return Array.from(s); }
  /* A checked word pack from the RLI Keyboard Hub (rli-hub.js), the same as rsk-core Suggester::with_pack:
     removed words leave, added words come after the built-in ones, a known misspelling offers its right spelling first. */
  var fixes = Object.create(null);
  if (PACK) {
    var gone = Object.create(null), seen = Object.create(null), merged = [];
    PACK.remove.forEach(function (w) { gone[w] = 1; });
    LIST.split('\n').map(function (w) { return w.trim(); }).concat(PACK.add).forEach(function (w) {
      if (!w || gone[w] || seen[w]) return;
      seen[w] = 1; merged.push(w);
    });
    LIST = merged.join('\n');
    PACK.fix.forEach(function (f) { if (!gone[f[1]]) fixes[f[0]] = f[1]; });
  }
  function isLetter(c) { var u = c.codePointAt(0); return u >= 0x10D00 && u <= 0x10D27; }
  function skeleton(w) { return cps(w).filter(function (c) { var u = c.codePointAt(0); return !(u >= 0x10D22 && u <= 0x10D27); }).join(''); }
  var words = [], skel = [], byFirst = {};
  LIST.split('\n').map(function (w) { return w.trim(); }).filter(Boolean).forEach(function (w) {
    if (w.indexOf('\u{10D00}\u{10D23}') !== -1) return;
    var s = skeleton(w), f = cps(s)[0];
    if (f !== undefined) (byFirst[f] = byFirst[f] || []).push(words.length);
    words.push(w); skel.push(s);
  });
  function currentWord(before) {
    var a = cps(before || ''), i = a.length;
    while (i > 0 && isLetter(a[i - 1])) i--;
    return a.slice(i).join('');
  }
  function suggest(before, max) {
    var w = currentWord(before), out = [];
    if (!w || !max) return out;
    if (fixes[w] !== undefined) out.push(fixes[w]);   /* a known misspelling: the right spelling first */
    var k = skeleton(w), first = cps(k)[0];
    if (first === undefined) return out;
    var idx = byFirst[first];
    if (!idx) return out;
    for (var n = 0; n < idx.length && out.length < max; n++) {
      var i = idx[n];
      if (skel[i] === k && words[i] !== w && out.indexOf(words[i]) === -1) out.push(words[i]);
    }
    for (n = 0; n < idx.length && out.length < max; n++) {
      i = idx[n];
      if (skel[i] !== k && skel[i].indexOf(k) === 0 && out.indexOf(words[i]) === -1) out.push(words[i]);
    }
    return out;
  }
  /* calc.rs */
  function digit(c) {
    if (c >= '0' && c <= '9') return [c.charCodeAt(0) - 48, false];
    var u = c.codePointAt(0); if (u >= 0x10D30 && u <= 0x10D39) return [u - 0x10D30, true];
    return null;
  }
  function op(c) { return { '+': '+', '-': '-', '\u2212': '-', '*': '*', '\u00D7': '*', 'x': '*', 'X': '*', '/': '/', '\u00F7': '/' }[c] || null; }
  function calc(before) {
    var t = (before || '').replace(/ +$/, '');
    if (t.slice(-1) !== '=') return null;
    var ch = cps(t.slice(0, -1)), start = ch.length;
    while (start > 0) { var c = ch[start - 1]; if (digit(c) || c === '.' || c === ' ' || (op(c) && c !== 'x' && c !== 'X')) start--; else break; }
    var expr = ch.slice(start).filter(function (c) { return c !== ' '; });
    if (!expr.length || expr.length > 64) return null;
    var nums = [], ops = [], roh = null, i = 0;
    while (i < expr.length) {
      var s = '', seen = false;
      if (!nums.length && i === 0 && (expr[i] === '-' || expr[i] === '\u2212')) { s = '-'; i++; }
      while (i < expr.length) {
        var d = digit(expr[i]);
        if (d) { if (roh === null) roh = d[1]; s += d[0]; seen = true; } else if (expr[i] === '.') s += '.'; else break;
        i++;
      }
      if (!seen) return null;
      if (!/^-?(\d+\.?\d*|\.\d+)$/.test(s)) return null;  /* what Rust's f64 parse accepts here */
      nums.push(Number(s));
      if (i < expr.length) { var o = op(expr[i]); if (!o) return null; ops.push(o); i++; if (i === expr.length) return null; }
    }
    if (!ops.length) return null;
    var n2 = [nums[0]], o2 = [];
    for (var k = 0; k < ops.length; k++) {
      var b = nums[k + 1];
      if (ops[k] === '*') n2.push(n2.pop() * b);
      else if (ops[k] === '/') { if (b === 0) return null; n2.push(n2.pop() / b); }
      else { o2.push(ops[k]); n2.push(b); }
    }
    var v = n2[0];
    for (k = 0; k < o2.length; k++) v = o2[k] === '+' ? v + n2[k + 1] : v - n2[k + 1];
    if (!isFinite(v) || Math.abs(v) >= 1e15) return null;
    var r;
    if (Math.abs(v - Math.round(v)) < 1e-9) r = String(v < 0 ? -Math.round(-v) : Math.round(v));
    else r = v.toFixed(6).replace(/0+$/, '').replace(/\.$/, '');
    if (r === '-0') r = '0';
    if (roh === true) r = r.replace(/[0-9]/g, function (x) { return String.fromCodePoint(0x10D30 + +x); });
    return r;
  }
  /* What the phone's suggestion bar shows for this text: the answer, or up to 3 words. */
  function bar(before) {
    var r = calc(before);
    if (r !== null) return { calc: r, words: [] };
    return { calc: null, words: suggest(before, 3) };
  }
  return { bar: bar, suggest: suggest, calc: calc, currentWord: currentWord, count: words.length, version: PACK ? PACK.version : 0 };
}
var RLI_SUGGEST = typeof RLI_WORDS !== 'undefined' ? RLI_SUGGEST_MAKE(RLI_WORDS) : null;
if (typeof module !== 'undefined') {
  /* Node (tests): the word list is read from shared/words.txt when it is present. */
  var wordsFile = require('path').join(__dirname, 'words.txt');
  module.exports = RLI_SUGGEST_MAKE(require('fs').existsSync(wordsFile) ? require('fs').readFileSync(wordsFile, 'utf8') : '');
}
