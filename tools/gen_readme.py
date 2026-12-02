#!/usr/bin/env python3
# Copyright (C) 2026 drdpj
# This program is free software: you can redistribute it and/or modify it
# under the terms of the GNU General Public License as published by the Free
# Software Foundation, either version 3 of the License, or (at your option)
# any later version. See LICENSE.
"""Build README.md from docs/README.template.md.

Renders the game's icons (from the same pixel art tools/mkgfx.py uses) into
docs/icons/*.png, takes a screenshot of the game running in jsbeeb into
docs/screenshot.png, and fills in the template:

  {{icon:NAME}}   an <img> of docs/icons/NAME.png
  {{screenshot}}  the screenshot

Usage:
  tools/gen_readme.py                  # icons, screenshot and README
  tools/gen_readme.py --no-screenshot  # keep the current screenshot
  tools/gen_readme.py --frames 3000    # how long to let the game run first

The screenshot needs Node.js (npx): it runs the jsbeeb MCP server
(https://www.npmjs.com/package/jsbeeb-mcp), boots disc/notulous.ssd on an
emulated Master 128 and captures a frame.
"""
import argparse
import base64
import json
import os
import re
import struct
import subprocess
import sys
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import mkgfx  # noqa: E402

DOCS = os.path.join(ROOT, "docs")
ICONS = os.path.join(DOCS, "icons")
TEMPLATE = os.path.join(DOCS, "README.template.md")
README = os.path.join(ROOT, "README.md")
SHOT = os.path.join(DOCS, "screenshot.png")
DISC = os.path.join(ROOT, "disc", "notulous.ssd")
JSBEEB_MCP = "jsbeeb-mcp@4.5.0"

# BBC colours by logical number (8 is the opaque black the game uses)
RGB = {0: (0, 0, 0), 1: (255, 0, 0), 2: (0, 255, 0), 3: (255, 255, 0),
       4: (0, 0, 255), 5: (255, 0, 255), 6: (0, 255, 255),
       7: (255, 255, 255), 8: (0, 0, 0)}
SX, SY = 8, 4        # a MODE 2 pixel is twice as wide as it is tall

POWER_NAMES = ["quake", "skins", "termites", "monsoon", "gorilla",
               "volcano", "harvest", "eclipse"]


def icon_art():
    """name -> rows of pixel-art characters (see mkgfx.CMAP)"""
    art = {name: rows for name, rows in zip(POWER_NAMES, mkgfx.POWER_ICONS)}
    art["tree"] = mkgfx.team(mkgfx.BANANA_TREE, "B")
    art["nana"] = mkgfx.NANA_ICON
    art["pop_player"] = mkgfx.team(mkgfx.POP_ICON, "B")
    art["pop_rival"] = mkgfx.team(mkgfx.POP_ICON, "R")
    art["peels"] = mkgfx.PEELS
    art["gorilla_player"] = mkgfx.team(mkgfx.GORILLA, "B")
    return art


def write_png(path, width, height, rgba_rows):
    """Write an RGBA PNG; rgba_rows is a list of bytes, one per row."""
    def chunk(kind, data):
        body = kind + data
        return (struct.pack(">I", len(data)) + body
                + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF))
    raw = b"".join(b"\0" + row for row in rgba_rows)
    png = (b"\x89PNG\r\n\x1a\n"
           + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(raw, 9))
           + chunk(b"IEND", b""))
    with open(path, "wb") as f:
        f.write(png)


def render_icon(rows, path):
    """Pixel art to PNG; '.' is transparent, everything else opaque."""
    out = []
    for r in rows:
        line = bytearray()
        for c in r:
            if c == ".":
                px = bytes((0, 0, 0, 0))
            else:
                px = bytes(RGB[mkgfx.CMAP[c]]) + b"\xff"
            line += px * SX
        out.extend([bytes(line)] * SY)
    write_png(path, len(rows[0]) * SX, len(rows) * SY, out)


class Mcp:
    """Just enough of an MCP stdio client to drive jsbeeb-mcp."""

    def __init__(self, cmd):
        self.p = subprocess.Popen(cmd, stdin=subprocess.PIPE,
                                  stdout=subprocess.PIPE, text=True)
        self.n = 0
        self.request("initialize", {
            "protocolVersion": "2024-11-05", "capabilities": {},
            "clientInfo": {"name": "gen_readme", "version": "1"}})
        self.send({"jsonrpc": "2.0", "method": "notifications/initialized"})

    def send(self, msg):
        self.p.stdin.write(json.dumps(msg) + "\n")
        self.p.stdin.flush()

    def request(self, method, params):
        self.n += 1
        self.send({"jsonrpc": "2.0", "id": self.n, "method": method,
                   "params": params})
        while True:
            line = self.p.stdout.readline()
            if not line:
                sys.exit("jsbeeb-mcp exited unexpectedly")
            msg = json.loads(line)
            if msg.get("id") == self.n:
                if "error" in msg:
                    sys.exit("jsbeeb-mcp: %s" % msg["error"])
                return msg["result"]

    def call(self, tool, **args):
        res = self.request("tools/call", {"name": tool, "arguments": args})
        if res.get("isError"):
            sys.exit("jsbeeb-mcp %s failed: %s" % (tool, res["content"]))
        return res["content"]

    def close(self):
        self.p.stdin.close()
        self.p.wait(timeout=10)


def take_screenshot(frames):
    if not os.path.exists(DISC):
        sys.exit("no disc image at %s: run make first" % DISC)
    mcp = Mcp(["npx", "-y", JSBEEB_MCP])
    try:
        text = mcp.call("create_machine", model="Master")[0]["text"]
        session = json.loads(text)["session_id"]
        mcp.call("boot_disc", session_id=session, image_path=DISC)
        mcp.call("run_frames", session_id=session, count=frames)
        for item in mcp.call("screenshot", session_id=session):
            if item.get("type") == "image":
                with open(SHOT, "wb") as f:
                    f.write(base64.b64decode(item["data"]))
                break
        else:
            sys.exit("jsbeeb-mcp returned no image")
        mcp.call("destroy_machine", session_id=session)
    finally:
        mcp.close()


def fill_template():
    with open(TEMPLATE) as f:
        text = f.read()

    def icon(m):
        name = m.group(1)
        if not os.path.exists(os.path.join(ICONS, name + ".png")):
            sys.exit("template asks for unknown icon %r" % name)
        return '<img src="docs/icons/%s.png" alt="%s" height="28">' % (name, name)

    text = re.sub(r"\{\{icon:(\w+)\}\}", icon, text)
    text = text.replace(
        "{{screenshot}}",
        '<img src="docs/screenshot.png" alt="Notulous in play" width="640">')
    header = ("<!-- Generated by tools/gen_readme.py from "
              "docs/README.template.md: edit that, not this. -->\n")
    with open(README, "w") as f:
        f.write(header + text)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--no-screenshot", action="store_true",
                    help="keep the existing docs/screenshot.png")
    ap.add_argument("--frames", type=int, default=2500,
                    help="frames to run before the screenshot (50 a second)")
    args = ap.parse_args()

    os.makedirs(ICONS, exist_ok=True)
    for name, rows in icon_art().items():
        render_icon(rows, os.path.join(ICONS, name + ".png"))
    if not args.no_screenshot:
        take_screenshot(args.frames)
    fill_template()
    print("README.md written")


if __name__ == "__main__":
    main()
