"""Build a standalone offline demo from the same UI shipped in the iPhone app."""
import base64
import hashlib
from pathlib import Path

project = Path(__file__).resolve().parents[1]
web = project / "App" / "Web"
html = (web / "index.html").read_text()
import re
css = (web / "style.css").read_text()
html = re.sub(r'<link\b[^>]*href="style\.css"[^>]*>', lambda _: "<style>" + css + "</style>", html)
hashes = []
def inline_script(match):
    name = match.group(1)
    code = 'window.H2_CONFIG={url:"",publishableKey:""};' if name == "config.js" else (web / name).read_text()
    digest = base64.b64encode(hashlib.sha256(code.encode()).digest()).decode()
    hashes.append("'sha256-" + digest + "'")
    return "<script>" + code + "</script>"

html = re.sub(r'<script src="([^"]+)"></script>', inline_script, html)
html = html.replace("script-src 'self'", "script-src " + " ".join(hashes)).replace("connect-src https://*.supabase.co", "connect-src 'none'")
(project / "Halla2-Demo.html").write_text(html)
