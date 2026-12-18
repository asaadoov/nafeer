"""Nafeer: a tiny web app used to demonstrate an automated delivery pipeline."""
import os

from flask import Flask, jsonify

app = Flask(__name__)

GREETING = "Hello from Nafeer"
VERSION = os.environ.get("APP_VERSION", "dev")

PAGE = """<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>Nafeer</title>
<style>
body{{margin:0;min-height:100vh;display:grid;place-items:center;background:#f0f0f0;
font-family:"Google Sans","Google Sans Flex",system-ui,sans-serif;color:#1e1e1e}}
main{{text-align:center;padding:24px}}
h1{{font-size:clamp(40px,7vw,96px);margin:0 0 16px}}
p{{font-size:28px;margin:0}}
code{{background:#c3ecf6;border:2px solid #1e1e1e;border-radius:12px;padding:4px 14px}}
.dots span{{display:inline-block;width:22px;height:22px;border-radius:50%;margin:0 6px 24px}}
</style></head>
<body><main>
<div class="dots"><span style="background:#ea4335"></span><span style="background:#4285f4"></span>
<span style="background:#34a853"></span><span style="background:#fbbc04"></span></div>
<h1>{greeting}</h1>
<p>version <code>{version}</code></p>
</main></body></html>"""


@app.get("/")
def home():
    return PAGE.format(greeting=GREETING, version=VERSION)


@app.get("/healthz")
def healthz():
    return jsonify(status="ok", version=VERSION)
