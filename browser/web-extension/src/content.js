/* RLI Rohingya Phonetic for web browsers: types Rohingya Script in any text box of any web page while the
   keyboard is ON (toolbar button, or Alt+Shift+K; Control+Shift+K on a Mac).
   Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
   Privacy: nothing typed is stored, logged or sent anywhere. The only stored value is ON or OFF.
   Word suggestions: the same word list and rules as the phone apps; they are worked out here in the page,
   the typed text never leaves it. */
(function () {
  'use strict';
  if (window.__rliRohingyaPhonetic) return;
  window.__rliRohingyaPhonetic = true;
  var api = (typeof chrome !== 'undefined' && chrome.storage) ? chrome : browser; /* chrome.* keeps callbacks in Chrome, Edge, Firefox and Safari */
  var on = false, rightAlt = false;
  var isMac = /Mac|iPhone|iPad/.test((navigator.userAgentData && navigator.userAgentData.platform) || navigator.platform || '');

  api.storage.local.get('on', function (r) { on = !!(r && r.on); });
  api.storage.onChanged.addListener(function (c) { if (c.on) { on = !!c.on.newValue; if (!on) hideBar(); } });

  var PLAIN = { password: 1, number: 1, tel: 1 }; /* email, web address (url) and search boxes type like any text box. Password, number and phone-number boxes: Rohingya keys, nothing added automatically. */
  var TEXTY = { text: 1, search: 1, password: 1, email: 1, url: 1, tel: 1, '': 1 };

  function editable(el) {
    if (!el) return null;
    if (el.tagName === 'TEXTAREA') return el.readOnly || el.disabled ? null : el;
    if (el.tagName === 'INPUT') {
      var t = (el.getAttribute('type') || 'text').toLowerCase();
      return (TEXTY[t] || t === 'number') && !el.readOnly && !el.disabled ? el : null;
    }
    if (el.isContentEditable) return el;
    return null;
  }

  function textBefore(el) {
    if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT') {
      var c = null;
      try { c = el.selectionStart; } catch (e) { c = null; }
      /* email and number boxes do not report the caret (it is at the end) and hide trailing spaces from the page,
         so the spaces typed since the last other key are remembered in el.__rliTail */
      if (c === null || c === undefined) return el.value.slice(-80) + (el.__rliTail || '');
      return el.value.slice(Math.max(0, c - 80), c);
    }
    var sel = el.ownerDocument.getSelection();
    if (!sel || !sel.rangeCount) return '';
    var r = sel.getRangeAt(0).cloneRange();
    r.collapse(true);
    try { r.setStart(el, 0); } catch (e) { return ''; }
    var s = r.toString();
    return s.slice(-80);
  }

  function insert(el, text) {
    if (!text) return;
    var doc = el.ownerDocument;
    /* insertText keeps Undo and works with page frameworks; fall back when a browser refuses it */
    var ok = false;
    try { ok = doc.execCommand('insertText', false, text); } catch (e) { ok = false; }
    if (ok) return;
    if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT') {
      var a = el.selectionStart, b = el.selectionEnd;
      if (a === null || a === undefined) { el.value += text; }
      else el.setRangeText(text, a, b, 'end');
      el.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'insertText', data: text }));
      return;
    }
    var sel = doc.getSelection();
    if (!sel || !sel.rangeCount) return;
    var range = sel.getRangeAt(0);
    range.deleteContents();
    var node = doc.createTextNode(text);
    range.insertNode(node);
    range.setStartAfter(node); range.collapse(true);
    sel.removeAllRanges(); sel.addRange(range);
    el.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'insertText', data: text }));
  }

  function plainField(el) {
    if (el.tagName !== 'INPUT') return false;
    return !!PLAIN[(el.getAttribute('type') || 'text').toLowerCase()];
  }

  /* email and number boxes hide trailing spaces from the page: remember them (used by textBefore) */
  window.addEventListener('input', function (e) {
    var el = e.target;
    if (!el || el.tagName !== 'INPUT') return;
    var c = null; try { c = el.selectionStart; } catch (x) { c = null; }
    if (c !== null && c !== undefined) return;
    var t = el.__rliTail || '';
    if (e.inputType === 'insertText' && /^ +$/.test(e.data || '')) el.__rliTail = t + e.data;
    else if (e.inputType === 'deleteContentBackward' && t) el.__rliTail = t.slice(1);
    else el.__rliTail = '';
  }, true);
  window.addEventListener('keyup', function (e) { if (e.code === 'AltRight') rightAlt = false; }, true);
  window.addEventListener('blur', function () { rightAlt = false; }, true);
  window.addEventListener('keydown', function (e) {
    if (e.code === 'AltRight') { rightAlt = true; return; }
    if (!on || e.isComposing || e.defaultPrevented) return;
    var el = editable(e.composedPath ? e.composedPath()[0] : e.target) || editable(document.activeElement);
    if (!el) return;
    /* English with AltGr (right Alt) on Windows, Linux and ChromeOS, and with Option on a Mac */
    var english = isMac ? (e.altKey && !e.ctrlKey && !e.metaKey) : (rightAlt || (e.getModifierState && e.getModifierState('AltGraph')));
    if (e.metaKey) return;                              /* Cmd shortcuts stay the system's */
    if (!english && (e.ctrlKey || e.altKey)) return;   /* Ctrl / left Alt shortcuts stay the system's */
    var numDigit = /^Numpad[0-9]$/.test(e.code) && /^[0-9]$/.test(e.key);
    var before = textBefore(el);
    var r = RLI.press(e.code, e.shiftKey, english, before, plainField(el), numDigit);
    if (!r) return;
    if (r.pass) { insert(el, r.text); later(el); return; }      /* Space and Enter still do their normal job */
    e.preventDefault(); e.stopPropagation();
    insert(el, r.text);
    later(el);
  }, true);

  /* ---------- Word suggestions: the phone apps' bar, under the text box ---------- */
  var SG = null, asked = false, host = null, box = null, cur = null, timer = 0;
  function load() {
    if (asked) return; asked = true;
    try {
      api.runtime.sendMessage({ rli: 'words' }, function (m) {
        if (!m || !m.words) { asked = false; return; }
        SG = RLI_SUGGEST_MAKE(m.words, m.pack || null);   /* pack = words checked by the hub signature (1.3.0) */
        if (m.font && typeof FontFace !== 'undefined') {
          try {
            var b = atob(m.font), u = new Uint8Array(b.length);
            for (var i = 0; i < b.length; i++) u[i] = b.charCodeAt(i);
            /* RLI Sans also holds Latin letters: keep it to the characters the Rohingya font covered before (Latin stays on the system font). */
            var f = new FontFace('RLI Rohingya Phonetic Suggestions', u.buffer, { unicodeRange: 'U+20, U+A0, U+AB, U+BB, U+60C, U+61B, U+61F, U+640, U+660, U+6D4, U+200C-200D, U+25CC, U+10D00-10D27, U+10D30-10D39' });
            f.load().then(function () { document.fonts.add(f); }).catch(function () {});
          } catch (e) {}
        }
        if (cur) refresh(cur);
      });
    } catch (e) { asked = false; }
  }
  function later(el) { clearTimeout(timer); timer = setTimeout(function () { refresh(el); }, 0); }
  function hideBar() { cur = null; if (host) host.style.display = 'none'; }
  function bar() {
    if (host && host.isConnected) return;
    host = document.createElement('rli-rohingya-phonetic-suggestions');
    host.style.cssText = 'all:initial;position:fixed;z-index:2147483647;display:none;left:0;top:0';
    var root = host.attachShadow({ mode: 'open' });
    root.innerHTML = '<style>' +
      '.b{direction:rtl;display:flex;align-items:stretch;background:#F2F3F5;border:1px solid #D5D8DD;border-radius:10px;box-shadow:0 4px 14px rgba(0,0,0,.18);padding:3px;font:15px/1 system-ui,sans-serif}' +
      'button{all:unset;cursor:pointer;padding:8px 14px;border-radius:7px;font:22px/1.25 "RLI Rohingya Phonetic Suggestions","RLI Sans",system-ui,sans-serif;color:#1d1d1f;white-space:nowrap}' +
      'button:hover{background:#E2E4E8}button:active{background:#C4C6CC}' +
      'i{width:1px;margin:6px 0;background:#C9CCD2}' +
      '</style><div class="b" role="listbox" aria-label="Suggestions"></div>';
    box = root.querySelector('.b');
    box.addEventListener('mousedown', function (e) { e.preventDefault(); }, true);   /* the text box keeps the focus */
    box.addEventListener('click', function (e) {
      var b = e.target.closest ? e.target.closest('button') : null;
      if (b && cur) pick(cur, b.dataset.w, b.dataset.c === '1');
    });
    (document.documentElement || document).appendChild(host);
  }
  function caretWordOk(el, n) {
    if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT') return el.selectionStart === el.selectionEnd;
    var sel = el.ownerDocument.getSelection();
    if (!sel || !sel.rangeCount || !sel.isCollapsed) return false;
    var nd = sel.anchorNode;
    return !!nd && nd.nodeType === 3 && sel.anchorOffset >= n;   /* the whole word is in this piece of text */
  }
  function refresh(el) {
    if (!on || !el || !el.isConnected || !el.matches(':focus') || plainField(el)) { hideBar(); return; }
    if (!SG) { cur = el; load(); return; }
    var bf = textBefore(el), r = SG.bar(bf), list = r.calc !== null ? [r.calc] : r.words;
    var w = SG.currentWord(bf);
    if (!list.length || (r.calc === null && !caretWordOk(el, w.length))) { hideBar(); return; }
    bar(); cur = el;
    box.textContent = '';
    list.forEach(function (x, i) {
      if (i) box.appendChild(document.createElement('i'));
      var b = document.createElement('button');
      b.textContent = r.calc !== null ? '= ' + x : x;
      b.dataset.w = x; b.dataset.c = r.calc !== null ? '1' : '';
      b.setAttribute('role', 'option');
      box.appendChild(b);                       /* right to left: the first (best) word is on the right */
    });
    place(el);
  }
  function place(el) {
    var rc = el.getBoundingClientRect(), vw = window.innerWidth, vh = window.innerHeight;
    host.style.display = 'block';
    var bw = host.offsetWidth || 200, bh = host.offsetHeight || 44;
    var x = Math.min(Math.max(4, rc.right - bw), vw - bw - 4);
    var y = rc.bottom + 6;
    if (y + bh > vh - 4) y = Math.max(4, rc.top - bh - 6);
    host.style.left = x + 'px'; host.style.top = y + 'px';
  }
  function pick(el, word, isCalc) {
    el.focus();
    if (isCalc) { insert(el, word); hideBar(); return; }          /* the answer goes after "=" */
    var n = SG.currentWord(textBefore(el)).length;                  /* UTF-16 length of the word being typed */
    if (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT') {
      var a = null; try { a = el.selectionStart; } catch (x) { a = null; }
      if (a === null || a === undefined) {                          /* email boxes: no caret, the word is at the end */
        el.value = el.value.slice(0, el.value.length - n) + word;
        el.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'insertReplacementText', data: word }));
        insert(el, ' '); later(el); return;
      }
      el.setSelectionRange(a - n, a);
    } else {
      var sel = el.ownerDocument.getSelection(), rg = sel.getRangeAt(0).cloneRange();
      rg.setStart(sel.anchorNode, sel.anchorOffset - n); sel.removeAllRanges(); sel.addRange(rg);
    }
    insert(el, word + ' ');                                         /* same as the phones: the word, then a space */
    later(el);
  }
  document.addEventListener('focusin', function (e) { var el = editable(e.composedPath ? e.composedPath()[0] : e.target); if (el) later(el); else hideBar(); }, true);
  document.addEventListener('focusout', function () { setTimeout(function () { if (!editable(document.activeElement)) hideBar(); }, 0); }, true);
  document.addEventListener('input', function (e) { var el = editable(e.composedPath ? e.composedPath()[0] : e.target); if (el) later(el); }, true);
  document.addEventListener('mouseup', function () { var el = editable(document.activeElement); if (el) later(el); }, true);
  window.addEventListener('keyup', function (e) {
    if (e.key === 'Escape') { hideBar(); return; }
    if (/^(Arrow|Home|End|Page)/.test(e.key)) { var el = editable(document.activeElement); if (el) later(el); }
  }, true);
  window.addEventListener('scroll', function () { if (cur && host && host.style.display !== 'none') place(cur); }, true);
  window.addEventListener('resize', function () { if (cur && host && host.style.display !== 'none') place(cur); });
})();
