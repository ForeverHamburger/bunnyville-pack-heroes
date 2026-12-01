#!/usr/bin/env python3
"""
Playwright WebGL real-engine Visual Slice QA:
Serves build/web over local ephemeral HTTP server, launches Chromium with WebGL,
plays through Town Twilight -> Dialogue & Bridge Crossing -> Moonlit Forest Combat -> Warm Dusk Settings,
verifies ZERO console/page errors, and composites a 2x2 1:1 visual showcase image.
"""

import http.server
import os
import socketserver
import threading
import time
from PIL import Image, ImageDraw
from playwright.sync_api import sync_playwright

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB_DIR = os.path.join(ROOT, "build", "web")
OUT_DIR = os.path.join(ROOT, "build", "qa_shots")
os.makedirs(OUT_DIR, exist_ok=True)


class QuietHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=WEB_DIR, **kwargs)
    def log_message(self, format, *args):
        pass


def start_server():
    httpd = socketserver.TCPServer(("127.0.0.1", 0), QuietHandler)
    port = httpd.server_address[1]
    t = threading.Thread(target=httpd.serve_forever, daemon=True)
    t.start()
    return httpd, port


def run_qa():
    httpd, port = start_server()
    url = f"http://127.0.0.1:{port}/index.html"
    errors = []

    with sync_playwright() as p:
        browser = p.chromium.launch(
            headless=True,
            args=[
                "--enable-webgl",
                "--ignore-gpu-blocklist",
                "--use-gl=angle",
                "--use-angle=swiftshader",
                "--disable-dev-shm-usage",
            ],
        )
        context = browser.new_context(viewport={"width": 960, "height": 540})
        page = context.new_page()
        page.on("pageerror", lambda err: errors.append(f"PAGEERROR: {err}"))
        page.on("console", lambda msg: errors.append(f"CONSOLE_ERR: {msg.text}") if msg.type == "error" else None)

        page.goto(url, wait_until="domcontentloaded", timeout=30000)
        # Wait for loader overlay to disappear
        page.wait_for_function("() => !document.getElementById('loader')", timeout=30000)
        page.wait_for_timeout(1400)

        # Click canvas to focus input
        page.mouse.click(480, 270)
        page.wait_for_timeout(300)

        # Shot 1: 暮光酒馆街角 (Town Twilight default spawn by campfire)
        s1 = os.path.join(OUT_DIR, "01_town_twilight.png")
        page.screenshot(path=s1)

        # Walk slightly left toward fireside traveler & press E for dialogue!
        page.keyboard.down("KeyA")
        page.wait_for_timeout(450)
        page.keyboard.up("KeyA")
        page.wait_for_timeout(150)
        page.keyboard.press("KeyE")
        page.wait_for_timeout(450)
        s2 = os.path.join(OUT_DIR, "02_town_dialogue.png")
        page.screenshot(path=s2)

        # Walk east ALL the way across the wooden bridge into the Moonlit Forest Clearing!
        # (SwiftShader runs ~30fps, so 10.5s cleanly walks x: 215 -> ~700 right into the ancient stone glade!)
        page.keyboard.down("KeyD")
        page.wait_for_timeout(10500)
        page.keyboard.up("KeyD")
        page.wait_for_timeout(200)

        # Perform combo sword slashes right in the Moonlit Forest glade!
        page.keyboard.press("KeyJ")
        page.wait_for_timeout(85)
        s3 = os.path.join(OUT_DIR, "03_moonlit_forest_combat.png")
        page.screenshot(path=s3)

        page.wait_for_timeout(260)
        page.keyboard.press("KeyJ")
        page.wait_for_timeout(260)
        page.keyboard.press("KeyJ")
        page.wait_for_timeout(90)
        s3b = os.path.join(OUT_DIR, "03b_forest_combo.png")
        page.screenshot(path=s3b)

        # Walk back west to the Tavern & Bridge square, switch lighting to 暖金黄昏, close popup for clean Warm Dusk view!
        page.keyboard.down("KeyA")
        page.wait_for_timeout(7200)
        page.keyboard.up("KeyA")
        page.wait_for_timeout(250)
        page.mouse.click(926, 32)
        page.wait_for_timeout(300)
        page.mouse.click(620, 204) # 暖金黄昏
        page.wait_for_timeout(250)
        page.mouse.click(676, 118) # 关闭 popup
        page.wait_for_timeout(300)
        s4 = os.path.join(OUT_DIR, "04_bridge_warm_dusk_settings.png")
        page.screenshot(path=s4)

        browser.close()
    httpd.shutdown()

    # Composite crisp 2x2 showcase sheet (1920x1080)
    grid = Image.new("RGBA", (1920, 1080), (20, 24, 36, 255))
    shots = [
        (s1, 0, 0),
        (s2, 960, 0),
        (s3, 0, 540),
        (s4, 960, 540),
    ]
    for path, gx, gy in shots:
        im = Image.open(path).convert("RGBA")
        grid.paste(im, (gx, gy))
    showcase = os.path.join(OUT_DIR, "stage1_webgl_showcase.png")
    grid.save(showcase)
    print("QA_ERRORS:", errors)
    print("SHOWCASE:", showcase)
    if errors:
        raise SystemExit(1)


if __name__ == "__main__":
    run_qa()
