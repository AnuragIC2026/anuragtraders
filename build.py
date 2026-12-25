"""Builds the app from app/index.src.html.

Two builds:
- index.html (the live site on app.anuragtraders.com, GitHub Pages): libraries and font come from
  this site's own vendor/ folder, a strict Content Security Policy is set, the page refuses to run
  inside another site's frame, and it signs in to the live Supabase database.
- app/index.html (the claude.ai copy): libraries from jsDelivr with tamper checks, never connects
  to the live database.
Every library is pinned to an exact version and checked with a SHA-384 integrity hash.
"""
import base64, hashlib, json, pathlib, re

here = pathlib.Path(__file__).parent
app = here / "app"
src = (app / "index.src.html").read_text()
logo = base64.b64encode((app / "logo.webp").read_bytes()).decode()
fav = base64.b64encode((app / "favicon.png").read_bytes()).decode()

# name: (file in vendor/, npm package@version, path inside the package)
LIBS = {
    "xlsx": ("xlsx-0.18.5.full.min.js", "xlsx@0.18.5", "dist/xlsx.full.min.js"),
    "jspdf": ("jspdf-4.2.1.umd.min.js", "jspdf@4.2.1", "dist/jspdf.umd.min.js"),
    "autotable": ("jspdf-autotable-5.0.9.min.js", "jspdf-autotable@5.0.9", "dist/jspdf.plugin.autotable.min.js"),
    "exceljs": ("exceljs-4.4.0.min.js", "exceljs@4.4.0", "dist/exceljs.min.js"),
    "jszip": ("jszip-3.10.1.min.js", "jszip@3.10.1", "dist/jszip.min.js"),
    "supabase": ("supabase-js-2.120.1.js", "@supabase/supabase-js@2.120.1", "dist/umd/supabase.js"),
}
SB = "jvbbjdocflfpeylpjmyg.supabase.co"


def sri(path):
    return "sha384-" + base64.b64encode(hashlib.sha384(path.read_bytes()).digest()).decode()


def b64sha256(text):
    return base64.b64encode(hashlib.sha256(text.encode()).digest()).decode()


hashes = {k: sri(here / "vendor" / f) for k, (f, _, _) in LIBS.items()}

GUARD = ("if(window.top!==window.self){try{window.top.location.replace(window.location.href)}"
         "catch(e){}document.documentElement.style.display='none';throw new Error('framed')}")
FONT = ("<style>@font-face{font-family:'Inter';font-style:normal;font-display:swap;font-weight:100 900;"
        "src:url(vendor/inter-latin-wght-normal.woff2) format('woff2')}</style>")
GFONT = '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&display=swap">'
assert GFONT in src


APPV = hashlib.sha256(src.encode()).hexdigest()[:12]


def make(live):
    urls = {k: (f"vendor/{f}" if live else f"https://cdn.jsdelivr.net/npm/{pkg}/{p}") for k, (f, pkg, p) in LIBS.items()}
    out = src.replace("__LOGO__", logo).replace("__FAV__", fav)
    out = out.replace("@@LIVE@@", "true" if live else "false").replace("@@APPV@@", APPV)
    out = out.replace("/*@@GUARD@@*/", GUARD if live else "")
    out = out.replace("@@LIB@@", json.dumps({k: v for k, v in urls.items() if k != "xlsx"}, separators=(",", ":")))
    out = out.replace("@@SRIMAP@@", json.dumps({urls[k]: hashes[k] for k in urls}, separators=(",", ":")))
    out = out.replace("@@SRC:xlsx@@", urls["xlsx"]).replace("@@SRI:xlsx@@", hashes["xlsx"])
    if live:
        out = out.replace(GFONT, FONT)
    scripts = re.findall(r"<script>(.*?)</script>", out, re.S)
    assert len(scripts) == 1, len(scripts)
    if live:
        csp = "; ".join([
            "default-src 'none'",
            f"script-src 'self' 'sha256-{b64sha256(scripts[0])}'",
            "style-src 'self' 'unsafe-inline'",
            "img-src 'self' data: blob:",
            "font-src 'self'",
            f"connect-src 'self' https://{SB} wss://{SB}",
            "worker-src 'self' blob:",
            "manifest-src 'self'",
            "base-uri 'none'",
            "form-action 'none'",
            "object-src 'none'",
            "upgrade-insecure-requests",
        ])
        head = (f'<meta http-equiv="Content-Security-Policy" content="{csp}">\n'
                '<meta name="referrer" content="no-referrer">\n'
                '<link rel="manifest" href="/manifest.webmanifest">\n'
                '<meta name="theme-color" content="#004c86">\n'
                '<link rel="apple-touch-icon" sizes="180x180" href="/icons/apple-touch-icon.png">')
    else:
        head = ""
    out = out.replace("<!--@@HEAD@@-->", head)
    assert "@@" not in out.replace("@@HEAD", ""), re.findall(r"@@\w+@@", out)
    return out


(here / "index.html").write_text(make(True))
(app / "index.html").write_text(make(False))
(here / ".nojekyll").write_text("")
# the app compares this with its own version and reloads itself when they differ
(here / "version.txt").write_text(APPV + "\n")
print("built index.html (live site) and app/index.html (claude.ai copy)")
