"""Exercise the built Three.js scene with a local, synthetic Android message sink."""
import os
import threading
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from playwright.sync_api import sync_playwright


class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass


def exercise(page):
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.add_init_script("""window.events=[];
        window.Bunly={postMessage:s=>events.push(JSON.parse(s))};
        let seq=0;
        window.command=type=>Bunly.onmessage({data:JSON.stringify({session:'test',v:1,seq:++seq,type})});
    """)
    page.goto(f"http://127.0.0.1:{server.server_port}/#test")
    page.wait_for_function("events.at(-1)?.place==='ramen'")
    page.click("#choose")
    for shift in (6, 12, 18, 0):
        page.locator("#dest button").last.click()
        assert page.evaluate("events.filter(e=>e.type==='clock').at(-1).offset") == shift
    page.locator("#dest button").nth(6).click()
    page.wait_for_timeout(500)
    page.mouse.move(69, 620)
    page.mouse.down()
    page.mouse.move(92, 620)
    page.mouse.up()
    assert page.locator("#choose").inner_text() == "Đi đến"
    order = ["home", "plaza", "ramen", "shop", "library", "shrine", "station"]
    for place in ["station", "home", "shrine", "shop", "library", "plaza", "ramen"]:
        if place in ("home","shop","station"):
            page.evaluate("id=>command('go:'+id)",place)
        else:
            page.click("#choose")
            page.locator("#dest button").nth(order.index(place)).click()
        page.wait_for_function("""id=>events.filter(e=>e.type==="location").at(-1).place===id &&
            document.querySelector('#choose').textContent==='Đi đến'""", arg=place, timeout=90000)
        if place == "shop":
            # A lamp near the entrance previously occluded most of the player.
            page.mouse.move(290, 350)
            page.mouse.down()
            page.mouse.move(175, 350, steps=5)
            page.mouse.up()
            page.wait_for_timeout(700)
            page.screenshot(path="build/town-shop-orbit.png")
        if place == "plaza":
            page.evaluate("command('festival')")
        page.wait_for_timeout(950)
        page.screenshot(path=f"build/town-{place}.png")
        for action in (["focusNpc"] if place in ["home","shrine"] else ["focusNpc","focusGuest"]):
            page.evaluate("type=>command(type)", action)
            assert page.locator("#hud").is_hidden()
            page.wait_for_timeout(720)
            page.screenshot(path=f"build/town-{place}-{action}.png")
            page.evaluate("command('resumeWalk')")
            assert page.locator("#stick").is_visible()
        print(place, flush=True)
    assert not errors, errors
    assert page.evaluate("events.every((e,i)=>e.session==='test'&&e.seq===i+1&&e.type!=='rendererLost')")
    # Exercise context loss only in this isolated test renderer.
    page.evaluate("""()=>document.querySelector('canvas').getContext('webgl2')
        .getExtension('WEBGL_lose_context').loseContext()""")
    page.wait_for_function("events.at(-1).type==='rendererLost'",timeout=5000)
    assert page.evaluate("events.filter(e=>e.type==='rendererLost').length===1")
    print("PASS 7 destinations, 12 NPC cameras, festival command, clock, joystick, WebGL loss")


if __name__ == "__main__":
    root = Path("build/world/assets/world")
    assert (root / "manifest.json").exists()
    with ThreadingHTTPServer(("127.0.0.1", 0), partial(Quiet, directory=str(root))) as server:
        threading.Thread(target=server.serve_forever, daemon=True).start()
        with sync_playwright() as engine:
            browser = engine.chromium.launch(
                executable_path=os.getenv("WORLD_CHROMIUM"),
                args=["--enable-unsafe-swiftshader"],
            )
            try:
                exercise(browser.new_page(viewport={"width":360,"height":700}))
            finally:
                browser.close()
                server.shutdown()
