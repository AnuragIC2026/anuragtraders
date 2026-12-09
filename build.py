"""Builds app/index.html from app/index.src.html by embedding app/logo.webp."""
import base64, pathlib
root = pathlib.Path(__file__).parent / "app"
src = (root / "index.src.html").read_text()
logo = base64.b64encode((root / "logo.webp").read_bytes()).decode()
(root / "index.html").write_text(src.replace("__LOGO__", logo))
print("built app/index.html")
