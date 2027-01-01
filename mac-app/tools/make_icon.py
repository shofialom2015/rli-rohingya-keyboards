"""Writes AppIcon.iconset for the Mac from the 1024-pixel artwork of the iPhone and iPad app.

A Mac icon is a rounded square of 824 pixels on a transparent canvas of 1024 pixels, with a soft shadow below it
(Apple's macOS icon template). Run from this folder:  python3 tools/make_icon.py
The build script turns the folder into AppIcon.icns with Apple's iconutil.
"""

import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ARTWORK = os.path.join(HERE, '..', 'ios', 'App', 'Assets.xcassets', 'AppIcon.appiconset', 'icon-1024.png')
ICONSET = os.path.join(HERE, 'AppIcon.iconset')

CANVAS, BODY, RADIUS = 1024, 824, 185
SCALE = 4  # the mask is drawn larger and reduced, for smooth corners


def rounded_mask(size, radius):
    big = Image.new('L', (size * SCALE, size * SCALE), 0)
    ImageDraw.Draw(big).rounded_rectangle([0, 0, size * SCALE - 1, size * SCALE - 1], radius * SCALE, fill=255)
    return big.resize((size, size), Image.LANCZOS)


def master():
    art = Image.open(ARTWORK).convert('RGB').resize((BODY, BODY), Image.LANCZOS)
    mask = rounded_mask(BODY, RADIUS)
    offset = (CANVAS - BODY) // 2
    shadow_alpha = Image.new('L', (CANVAS, CANVAS), 0)
    shadow_alpha.paste(mask, (offset, offset + 10))
    shadow_alpha = ImageChops.multiply(
        shadow_alpha.filter(ImageFilter.GaussianBlur(10)), Image.new('L', (CANVAS, CANVAS), 77)
    )
    icon = Image.new('RGBA', (CANVAS, CANVAS), (0, 0, 0, 0))
    icon.putalpha(shadow_alpha)
    icon.paste(art, (offset, offset), mask)
    return icon


def main():
    os.makedirs(ICONSET, exist_ok=True)
    icon = master()
    for points in (16, 32, 128, 256, 512):
        for factor in (1, 2):
            pixels = points * factor
            name = f'icon_{points}x{points}{"@2x" if factor == 2 else ""}.png'
            icon.resize((pixels, pixels), Image.LANCZOS).save(os.path.join(ICONSET, name), optimize=True)
    print('wrote', ICONSET)


if __name__ == '__main__':
    main()
