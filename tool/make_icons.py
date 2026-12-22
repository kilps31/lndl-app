#!/usr/bin/env python3
"""Makes the app's icons from the site's own icon (the one its installable web app shows).

  python3 tool/make_icons.py --icon icon-1024.png --maskable icon-maskable-512.png

--icon      the site's public/icon.svg drawn at 1024x1024 or more. The site's own PNGs are Chrome's drawing of
            that file, so draw it with Chrome (or Chromium) too: other SVG drawers soften the laser's glow differently.
--maskable  the site's public/icon-maskable-512.png (the same picture with room around the dragon, for round masks).

Writes:
  iPhone   ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png: every size its Contents.json lists, without
           transparency (the App Store refuses an icon that has any). iOS rounds the corners itself.
  Android  res/mipmap-*/ic_launcher.png: the square icon, for Android 7 and older.
           res/mipmap-*/ic_launcher_foreground.png: Android 8 and later (mipmap-anydpi-v26/ic_launcher.xml). A 108 dp
           layer with the maskable picture in its middle 72 dp (the part a launcher's circle or rounded square shows)
           and the picture's own background color run continued to the layer's edges (seen only while a launcher
           moves the layer).

Needs Pillow and numpy.
"""
import argparse
import json
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICONSET = os.path.join(ROOT, 'ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset')
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
# the background of the site's icon.svg: a straight run from the top left corner to the bottom right one
TOP_LEFT, BOTTOM_RIGHT = (0x1A, 0x22, 0x33), (0x0F, 0x11, 0x15)


def shrink(im, px):
    return im.resize((px, px), Image.LANCZOS)


def save(im, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.convert('RGB').save(path)   # no transparency anywhere: the App Store refuses it, and Android needs none here


def layer(maskable, px):
    """an Android 8+ foreground layer px wide: the maskable picture over the middle two thirds, the background around it"""
    art = round(px * 72 / 108)
    off = (px - art) / 2
    # each pixel's place in the picture's own 512 units, then how far along the top-left to bottom-right run it is
    c = (np.arange(px) + 0.5 - off) * 512 / art
    t = np.clip((c[None, :] + c[:, None]) / 1024, 0, 1)[..., None]
    rgb = np.array(TOP_LEFT, float) * (1 - t) + np.array(BOTTOM_RIGHT, float) * t
    im = Image.fromarray(np.round(rgb).astype(np.uint8), 'RGB')
    im.paste(shrink(maskable, art), (round(off), round(off)))
    return im


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--icon', required=True)
    ap.add_argument('--maskable', required=True)
    a = ap.parse_args()
    icon = Image.open(a.icon).convert('RGB')
    maskable = Image.open(a.maskable).convert('RGB')
    if icon.size[0] != icon.size[1] or icon.size[0] < 1024:
        raise SystemExit('--icon must be square and at least 1024 pixels wide')
    if maskable.size[0] != maskable.size[1]:
        raise SystemExit('--maskable must be square')

    made = 0
    for item in json.load(open(os.path.join(ICONSET, 'Contents.json')))['images']:
        pt = float(item['size'].split('x')[0])
        px = round(pt * int(item['scale'].rstrip('x')))
        save(shrink(icon, px), os.path.join(ICONSET, item['filename']))
        made += 1
    for name, k in DENSITIES.items():
        save(shrink(icon, round(48 * k)), os.path.join(RES, 'mipmap-' + name, 'ic_launcher.png'))
        save(layer(maskable, round(108 * k)), os.path.join(RES, 'mipmap-' + name, 'ic_launcher_foreground.png'))
        made += 2
    print('wrote', made, 'pictures')


if __name__ == '__main__':
    main()
