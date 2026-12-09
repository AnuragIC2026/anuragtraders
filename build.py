"""Builds app/index.html from app/index.src.html by embedding app/logo.webp."""
import base64, pathlib
root = pathlib.Path(__file__).parent / "app"
src = (root / "index.src.html").read_text()
logo = base64.b64encode((root / "logo.webp").read_bytes()).decode()
out = src.replace("__LOGO__", logo)
(root / "index.html").write_text(out)
docs = root.parent / "docs"
docs.mkdir(exist_ok=True)
(docs / "index.html").write_text(out)
(docs / ".nojekyll").write_text("")
(root.parent / "index.html").write_text(out)
(root.parent / ".nojekyll").write_text("")
print("built index.html, app/index.html and docs/index.html")
