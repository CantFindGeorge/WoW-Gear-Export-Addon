"""Builds the Gear Export crest logo (no star) in several sizes.

Letters are converted to outlines from the Cinzel font so the output
does not depend on installed fonts.
"""
import sys
from io import BytesIO

import cairosvg
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from PIL import Image

FONT, OUT = sys.argv[1], sys.argv[2]

font = TTFont(FONT)
gs = font.getGlyphSet()
cmap = font.getBestCmap()
upm = font["head"].unitsPerEm


def letters_path(text, size, tracking, center_x, center_y):
    """Return an SVG path for text, centered on (center_x, center_y)."""
    scale = size / upm
    names = [cmap[ord(c)] for c in text]
    # Measure total width and cap bounds in font units
    x, ymin, ymax, xs = 0, None, None, []
    for n in names:
        xs.append(x)
        bp = BoundsPen(gs)
        gs[n].draw(bp)
        if bp.bounds:
            ymin = bp.bounds[1] if ymin is None else min(ymin, bp.bounds[1])
            ymax = bp.bounds[3] if ymax is None else max(ymax, bp.bounds[3])
        x += gs[n].width + tracking / scale
    width = x - tracking / scale
    left = center_x - width * scale / 2
    base = center_y + (ymax + ymin) / 2 * scale
    pen = SVGPathPen(gs)
    for n, gx in zip(names, xs):
        tp = TransformPen(pen, (scale, 0, 0, -scale, left + gx * scale, base))
        gs[n].draw(tp)
    return pen.getCommands()


SHIELD = "M100 8 L178 36 V98 C178 146 144 178 100 194 C56 178 22 146 22 98 V36 Z"
INNER = "M100 24 L164 47 V98 C164 137 137 163 100 177 C63 163 36 137 36 98 V47 Z"


def svg(detail, background=None):
    """detail: 'full' for large sizes, 'small' for in-game icon sizes."""
    if detail == "full":
        letters = letters_path("GE", 70, -3, 100, 98)
        body = f"""
<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1">
<stop offset="0" stop-color="#f8dc84"/><stop offset="0.55" stop-color="#d39b34"/><stop offset="1" stop-color="#93601a"/>
</linearGradient></defs>
<path d="{SHIELD}" fill="#1b2233" stroke="url(#g)" stroke-width="8" stroke-linejoin="round"/>
<path d="{INNER}" fill="none" stroke="#d39b34" stroke-opacity="0.55" stroke-width="1.5"/>
<path d="{letters}" fill="url(#g)"/>"""
    else:
        letters = letters_path("GE", 80, -2, 100, 98)
        body = f"""
<path d="{SHIELD}" fill="#1b2233" stroke="#e0ae48" stroke-width="13" stroke-linejoin="round"/>
<path d="{letters}" fill="#f0c860"/>"""
    # Large versions get padding so the shield is not clipped by rounded or cropped avatars
    box = "-16 -16 232 232" if detail == "full" else "0 0 200 200"
    bg = f'<rect x="-16" y="-16" width="232" height="232" fill="{background}"/>' if background else ""
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}">{bg}{body}</svg>'


def render(svg_text, size):
    png = cairosvg.svg2png(bytestring=svg_text.encode(), output_width=size, output_height=size)
    return Image.open(BytesIO(png)).convert("RGBA")


full, small = svg("full"), svg("small")
open(f"{OUT}/GearExport-logo.svg", "w").write(full)

# CurseForge / general use
for size in (512, 256):
    render(full, size).save(f"{OUT}/GearExport-logo-{size}.png")
render(svg("full", "#0e1118"), 512).save(f"{OUT}/GearExport-logo-512-dark-background.png")

# CurseForge project avatar must be exactly 400x400
render(full, 400).save(f"{OUT}/GearExport-curseforge-avatar-400.png")
render(svg("full", "#0e1118"), 400).save(f"{OUT}/GearExport-curseforge-avatar-400-dark-background.png")

# In-game: AddOns list and minimap button (TGA, power-of-two size)
icon64 = render(small, 64)
icon64.save(f"{OUT}/icon.tga")
icon64.save(f"{OUT}/icon-64-preview.png")

# Window background logo (512x512 TGA, transparent background)
render(full, 512).save(f"{OUT}/logo.tga")
print("done")
