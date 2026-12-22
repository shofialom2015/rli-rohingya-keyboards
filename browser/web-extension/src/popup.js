var api = (typeof chrome !== 'undefined' && chrome.storage) ? chrome : browser; /* chrome.* keeps callbacks in Chrome, Edge, Firefox and Safari */
var sw = document.getElementById('sw'), lab = document.getElementById('lab');
function draw(on) { sw.setAttribute('aria-checked', on ? 'true' : 'false'); lab.textContent = on ? 'Keyboard is ON' : 'Keyboard is OFF'; }
api.storage.local.get('on', function (r) { draw(!!(r && r.on)); });
sw.addEventListener('click', function () {
  var on = sw.getAttribute('aria-checked') !== 'true';
  api.storage.local.set({ on: on }); draw(on);
});

/* Notices from the publisher, Shofi Alom (only from a word pack signed by the RLI Keyboard Hub). Shown as plain text. */
var box = document.getElementById('notices');
api.runtime.sendMessage({ rli: 'notices' }, function (r) {
  ((r && r.notices) || []).forEach(function (n) {
    var d = document.createElement('section'), s = document.createElement('small'), b = document.createElement('b'),
        t = document.createElement('div'), x = document.createElement('button');
    d.className = 'ntc'; s.textContent = 'Notice from Shofi Alom'; b.textContent = n.title; t.textContent = n.text;
    x.textContent = 'Close';
    x.addEventListener('click', function () { api.runtime.sendMessage({ rli: 'close-notice', id: n.id }, function () {}); d.remove(); });
    d.appendChild(s); if (n.title) d.appendChild(b); d.appendChild(t); d.appendChild(x); box.appendChild(d);
  });
});
