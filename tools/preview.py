#!/usr/bin/env python3
"""A picture of CrownFall's windows from the mock client, to check the look before the game sees it.

    python3 tools/preview.py                 # every scene, into tests/output/preview/
    python3 tools/preview.py call log        # some scenes
    python3 tools/preview.py --list          # the scene names

Each scene (tests/ui/preview_scenes.lua) runs CrownFall in the mock client up to a screen; tests/ui/cf_preview.lua
lays its frames out from their anchors and writes an HTML page with the addon's own fonts and icons; Playwright's
Chromium screenshots it. A sketch of the game's drawing, not the game: text widths and pixel snapping differ a little.
Needs lupa (as the tests do), Pillow for the icons, and node with Playwright.
"""
import argparse, base64, json, os, re, subprocess, sys

try:
    from lupa.lua51 import LuaRuntime
except ImportError:
    print("lupa (Lua 5.1) is required: pip install \"lupa>=2.8,<3\"")
    sys.exit(2)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "CrownFall", "Media")

SHOT_JS = r"""
const { chromium } = require('playwright');
const jobs = JSON.parse(require('fs').readFileSync(0, 'utf8'));
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: jobs.w, height: jobs.h }, deviceScaleFactor: jobs.scale });
  for (const j of jobs.shots) {
    await p.goto('file://' + j.html);
    await p.evaluate(() => document.fonts.ready);
    await p.waitForTimeout(150);
    await p.screenshot({ path: j.png, clip: j.clip });
    console.log(j.png);
  }
  await b.close();
})();
"""


def media(out):
    from PIL import Image
    dst = os.path.join(out, "media")
    os.makedirs(dst, exist_ok=True)
    for f in os.listdir(MEDIA):
        if f.lower().endswith(".tga"):
            Image.open(os.path.join(MEDIA, f)).convert("RGBA").save(os.path.join(dst, f[:-4] + ".png"))


def inline(html, out):
    """Chromium won't use a file:// image as a CSS mask, so the icons go in the page as data URIs"""
    cache = {}

    def data(m):
        name = m.group(1)
        if name not in cache:
            with open(os.path.join(out, "media", name), "rb") as f:
                cache[name] = "data:image/png;base64," + base64.b64encode(f.read()).decode()
        return "url(" + cache[name] + ")"

    with open(html, encoding="utf-8") as f:
        text = f.read()
    text = re.sub(r"url\(media/([^)]+)\)", data, text)
    with open(html, "w", encoding="utf-8") as f:
        f.write(text)


def lua_runtime():
    dirs = ["tests"] + sorted(os.path.join(r, d).replace(os.sep, "/") for r, ds, _ in os.walk("tests") for d in ds)
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute("package.path = %s .. package.path" % repr("".join("./%s/?.lua;" % d for d in dirs)))
    lua.execute("function check() end")
    return lua


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("scenes", nargs="*")
    ap.add_argument("--out", default="tests/output/preview")
    ap.add_argument("--scale", type=float, default=1)
    ap.add_argument("--list", action="store_true")
    args = ap.parse_args()
    os.chdir(ROOT)
    names = list(lua_runtime().execute('return require("preview_scenes").Names()').values())
    if args.list:
        print("\n".join(names))
        return
    out = os.path.abspath(args.out)
    os.makedirs(out, exist_ok=True)
    media(out)
    fonts = "file://" + os.path.join(MEDIA, "Fonts") + "/"
    shots, w, h = [], 1920, 1080
    for name in args.scenes or names:
        lua = lua_runtime()
        html = os.path.join(out, name + ".html")
        try:
            x, y, cw, ch = lua.execute(
                'local S, P = require("preview_scenes"), require("cf_preview")\n'
                'local root = S.Run(%s)\n'
                'local errs = MOCK.errors\n'
                'for _, e in ipairs(errs) do print("lua error: " .. e) end\n'
                'return P.Shot(%s, { root = root, fonts = %s })' % (repr(name), repr(html), repr(fonts)))
        except Exception as e:
            print("%s: %s" % (name, str(e)[:800]))
            continue
        inline(html, out)
        w, h = int(lua.globals().UIParent.w), int(lua.globals().UIParent.h)
        x, y = max(0, x), max(0, y)
        cw, ch = min(cw, w - x), min(ch, h - y)
        shots.append({"html": html, "png": os.path.join(out, name + ".png"),
                      "clip": {"x": x, "y": y, "width": cw, "height": ch}})
    if not shots:
        sys.exit(1)
    jobs = json.dumps({"w": w, "h": h, "scale": args.scale, "shots": shots})
    subprocess.run(["node", "-e", SHOT_JS], input=jobs.encode(), check=True)


if __name__ == "__main__":
    main()
