"""Builds rpn35-mobile.html from mobile-template.html + the engine in rpn35.html."""
import pathlib, re
here = pathlib.Path(__file__).parent
desktop = (here / "rpn35.html").read_text(encoding="utf-8")
engine = re.search(r"/\*ENGINE-START\*/(.*?)/\*ENGINE-END\*/", desktop, re.S).group(1)
tpl = (here / "mobile-template.html").read_text(encoding="utf-8")
(here / "rpn35-mobile.html").write_text(tpl.replace("/*__ENGINE__*/", engine), encoding="utf-8")
print("built rpn35-mobile.html")
