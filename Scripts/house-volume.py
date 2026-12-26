"""Bake relief volumes once from the complete atlas with a local browser."""
from pathlib import Path
from base64 import b64decode, b64encode
from playwright.sync_api import sync_playwright

script = Path(__file__).with_name('volume.js').read_text()
with sync_playwright() as pw:
    browser = pw.chromium.launch(channel="chrome")
    try:
        page = browser.new_page()
        for sheet in sorted(Path("Beasts").glob("*.webp")):
            if sheet.stem.endswith("-icon"):
                continue
            out = b64decode(page.evaluate("(" + script + ")", b64encode(sheet.read_bytes()).decode()))
            assert len(out) == 768 * 768 and max(out) > 64
            sheet.with_suffix(".volume").write_bytes(out)
            print(sheet.stem, max(out), flush=True)
    finally:
        browser.close()
