"""Bygger telefon-appen rpn/index.html (PWA) ud fra rpn35-mobile.html.
Kør: python3 rpn35-kilde/build.py && python3 rpn35-kilde/build_pwa.py
Motoren rettes kun i rpn35.html (mellem ENGINE-START og ENGINE-END)."""
import pathlib
here = pathlib.Path(__file__).parent
out = here.parent / "rpn" / "index.html"
s = (here / "rpn35-mobile.html").read_text(encoding="utf-8")
head = """<link rel="manifest" href="manifest.webmanifest">
<link rel="icon" href="icon-192.png">
<link rel="apple-touch-icon" href="icon-192.png">
</head>"""
tail = """<script>
/* PWA og integration med Mat A-øve-appen (indlejret som iframe med ?embed) */
window.rpnGetX = function () {
  try { finalize(); } catch (e) {}
  render();
  return st.stack[0];
};
window.rpnReload = function () {           /* hent stak fra localStorage, hvis den anden app har ændret den */
  try { const s = JSON.parse(localStorage.getItem(STORE_KEY)); if (s && Array.isArray(s.stack) && !entry) { st = Object.assign(st, s); render(); } } catch (e) {}
};
window.addEventListener("storage", (e) => { if (e.key === STORE_KEY) window.rpnReload(); });
if (!/[?&]embed/.test(location.search) && "serviceWorker" in navigator && location.protocol === "https:")
  navigator.serviceWorker.register("../sw.js", { scope: "../" }).catch(() => {});
</script>
</body>"""
assert s.count("</head>") == 1 and s.count("</body>") == 1
s = s.replace("</head>", head).replace("</body>", tail)
out.write_text(s, encoding="utf-8")
print("built", out)
