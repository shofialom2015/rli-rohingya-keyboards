/* RLI Rohingya Phonetic: typing engine shared by the browser extensions and the ChromeOS input method.
   Layout 1.0: Shift on a key with no second letter types nothing, mirrored brackets, the ` key English only,
   AltGr/Option types English (US), Rohingya digits on the number row and number pad, automatic Sakin,
   no hidden direction marks (never U+200F / U+200E), and no mark restrictions: the Sakin key types a Sakin
   wherever it is pressed. Needs rli-data.js loaded first.
   Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute. */
var RLI = (function (D) {
  'use strict';
  var MARK = /[\u{10D24}-\u{10D27}]/u; /* Harbhai, Tela, Taana, Thossi: looked past when deciding Sakin */
  var THOSSI = '\u{10D27}';

  /* Locked change 4: may the Sakin key type here? Only right after one of the 15 Sakin letters,
     with or without Thossi between. Not after the 13 other letters, a vowel, a digit, a space,
     the start of a line, another Sakin or any other mark. */
  function sakinKeyOk(before) {
    var a = Array.from(before || ''), j = a.length - 1;
    while (j >= 0 && a[j] === THOSSI) j--;
    return j >= 0 && D.auto.indexOf(a[j]) !== -1;
  }

  /* Sakin to add before a word ends, given the text before the caret. '' when none. */
  function sakinFor(before) {
    var a = Array.from(before || ''), j = a.length - 1;
    while (j >= 0 && MARK.test(a[j])) j--;
    return (j >= 0 && D.auto.indexOf(a[j]) !== -1) ? D.sakin : '';
  }

  /* One key press.
     code: KeyboardEvent.code (physical key), shift: Shift held, english: AltGr/Option held,
     before: text before the caret, plain: true in web address, email, password and number boxes
     (nothing is added automatically there), numpadDigit: true when a number-pad key types a digit.
     Returns null when the key is not the keyboard's (let the system handle it), otherwise
     {text: what to insert ('' = nothing), pass: true when the original key must still go through
     after inserting text (Space, Enter)}. */
  function press(code, shift, english, before, plain, numpadDigit) {
    var sak = plain ? '' : sakinFor(before);
    if (code === 'Space') return { text: sak, pass: true };
    if (code === 'Enter' || code === 'NumpadEnter') return { text: sak, pass: true };
    if (/^Numpad[0-9]$/.test(code)) return numpadDigit ? { text: D.numpad[code], pass: false } : null;
    if (english) {
      var e = D.english[code];
      return e ? { text: shift ? e[1] : e[0], pass: false } : null;
    }
    var v = D.layout[code];
    if (!v) return null;
    var ch = shift ? v[1] : v[0];
    if (!ch) return { text: '', pass: false }; /* blank key: types nothing */
    if (D.seps.indexOf(ch) !== -1) return { text: sak + ch, pass: false };
    return { text: ch, pass: false };
  }

  return { press: press, sakinFor: sakinFor, sakinKeyOk: sakinKeyOk, data: D };
})(typeof RLI_DATA !== 'undefined' ? RLI_DATA : (typeof require === 'function' ? require('./rli-data.json') : null));
if (typeof module !== 'undefined') module.exports = RLI;
