"""Иконка DuneLift: слоистые дюны, терракотовое солнце, силуэт штанги. Требует pillow и numpy."""
import json, math, pathlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N, SS = 1024, 2
S = N * SS
ROOT = pathlib.Path(__file__).resolve().parent.parent
CAT = ROOT / "Resources" / "Assets.xcassets"
SET = CAT / "AppIcon.appiconset"
SET.mkdir(parents=True, exist_ok=True)


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def vgrad(top, bottom, y0=0.0, y1=1.0):
    t = np.clip((np.linspace(0, 1, S) - y0) / (y1 - y0), 0, 1)[:, None]
    row = np.array(rgb(top)) * (1 - t) + np.array(rgb(bottom)) * t
    return Image.fromarray(np.repeat(row[:, None, :], S, axis=1).round().astype("uint8"))


def dune(points, top, bottom, y0, y1, canvas):
    """Слой дюны по опорным точкам (косинусная интерполяция)."""
    xs, ys = [], []
    for (xa, ya), (xb, yb) in zip(points, points[1:]):
        for i in range(60):
            t = i / 60
            m = (1 - math.cos(math.pi * t)) / 2
            xs.append((xa + (xb - xa) * t) * S)
            ys.append((ya + (yb - ya) * m) * S)
    poly = list(zip(xs, ys)) + [(S, points[-1][1] * S), (S, S), (0, S)]
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).polygon(poly, fill=255)
    canvas.paste(vgrad(top, bottom, y0, y1), (0, 0), mask)


img = vgrad("#F8EBD6", "#EFC79A", 0.0, 0.62)

# Солнце с мягким ореолом
halo = Image.new("L", (S, S), 0)
d = ImageDraw.Draw(halo)
cx, cy, r = 0.5 * S, 0.405 * S, 0.245 * S
d.ellipse([cx - r * 1.32, cy - r * 1.32, cx + r * 1.32, cy + r * 1.32], fill=80)
halo = halo.filter(ImageFilter.GaussianBlur(S * 0.03))
img.paste(Image.new("RGB", (S, S), rgb("#F2A878")), (0, 0), halo)
sun = Image.new("L", (S, S), 0)
ImageDraw.Draw(sun).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
img.paste(vgrad("#E0683C", "#C44A26", 0.18, 0.68), (0, 0), sun)

# Дальняя дюна
dune([(0, .60), (.28, .545), (.62, .625), (1, .56)], "#DDB184", "#CC9A69", .54, .8, img)

# Штанга на линии горизонта
d = ImageDraw.Draw(img)
ink, by = rgb("#241A15"), 0.462 * S


def rr(x0, x1, half, rad):
    d.rounded_rectangle([x0 * S, by - half * S, x1 * S, by + half * S], radius=rad * S, fill=ink)


rr(.085, .915, .0135, .0135)
for sgn in (-1, 1):
    for a, b, h in ((.232, .292, .158), (.302, .350, .118), (.360, .388, .074)):
        x0, x1 = .5 + sgn * a, .5 + sgn * b
        rr(min(x0, x1), max(x0, x1), h, .017)

# Передние дюны: каждая следующая темнее и контрастнее
dune([(0, .70), (.34, .605), (.74, .715), (1, .655)], "#C98B58", "#B06F40", .60, .86, img)
dune([(0, .735), (.22, .765), (.66, .675), (1, .79)], "#A65F35", "#8A4928", .67, .92, img)
dune([(0, .90), (.40, .795), (.78, .885), (1, .845)], "#6E3A22", "#4A2718", .79, 1.0, img)

out = img.resize((N, N), Image.LANCZOS).convert("RGB")
out.save(SET / "AppIcon.png", optimize=True)

info = {"author": "xcode", "version": 1}
dump = lambda p, o: p.write_text(json.dumps(o, indent=2) + "\n")
dump(CAT / "Contents.json", {"info": info})
dump(SET / "Contents.json", {"images": [{"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}], "info": info})


def comp(h):
    r_, g, b = rgb(h)
    return {"alpha": "1.000", "red": f"0x{r_:02X}", "green": f"0x{g:02X}", "blue": f"0x{b:02X}"}


acc = CAT / "AccentColor.colorset"
acc.mkdir(exist_ok=True)
dump(acc / "Contents.json", {"colors": [
    {"color": {"color-space": "srgb", "components": comp("#D45B32")}, "idiom": "universal"},
    {"appearances": [{"appearance": "luminosity", "value": "dark"}], "color": {"color-space": "srgb", "components": comp("#EB754B")}, "idiom": "universal"},
], "info": info})
assert out.size == (N, N) and out.mode == "RGB"
print("AppIcon.png", out.size, out.mode)
