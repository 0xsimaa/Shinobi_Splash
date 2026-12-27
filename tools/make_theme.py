#!/usr/bin/env python3
"""Build your own boot animation into ./theme (then: sudo bash install.sh).

  python3 tools/make_theme.py --color blue --title "MY NAME"
  python3 tools/make_theme.py --image ~/Pictures/me.png --background ~/Pictures/wall.jpg
  python3 tools/make_theme.py --from my-animation.gif --preview preview.gif
"""
import argparse, re, shutil, subprocess, sys
from pathlib import Path

try:
    import numpy as np, cv2
    from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageSequence
except ImportError as e:
    sys.exit(f"Missing module: {e.name}. Arch: sudo pacman -S python-numpy python-opencv python-pillow noto-fonts-cjk")

W, H, CX, CY = 800, 600, 400, 256
BG = (8, 4, 5)
MAX_FRAMES = 60          # more frames make the initramfs large
# channel order applied to the fire colours, and the loading bar colour
COLORS = {
    "orange": ((0, 1, 2), (255, 154, 60)),
    "blue":   ((2, 1, 0), (80, 170, 255)),
    "purple": ((1, 2, 0), (176, 112, 255)),
    "green":  ((1, 0, 2), (110, 220, 110)),
    "red":    ((0, 2, 2), (224, 48, 61)),
}

p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
p.add_argument("--title", default="SHINOBI")
p.add_argument("--subtitle", default="Awakening...")
p.add_argument("--symbol", default="忍", help="text in the middle of the ring")
p.add_argument("--color", choices=COLORS, default="orange")
p.add_argument("--image", help="your picture in the middle of the ring (replaces --symbol)")
p.add_argument("--background", help="wallpaper behind the animation")
p.add_argument("--from", dest="source", help="use a GIF/WebP, or a folder of images, instead of fire")
p.add_argument("--out", default=str(Path(__file__).resolve().parent.parent / "theme"))
p.add_argument("--preview", help="also save an animated GIF preview")
a = p.parse_args()

def font(size, cjk=False):
    q = "Noto Serif CJK JP:bold" if cjk else "DejaVu Serif"
    f = subprocess.check_output(["fc-match", "-f", "%{file}", q]).decode()
    return ImageFont.truetype(f, size)

def fit(draw, text, size, width, cjk=False):
    f = font(size, cjk)
    while size > 10 and draw.textlength(text, font=f) > width:
        size -= 2
        f = font(size, cjk)
    return f

def backdrop():
    base = Image.new("RGB", (W, H), BG)
    if not a.background:
        return np.array(base, np.float32)
    wall = ImageOps.fit(Image.open(a.background).convert("RGB"), (W, H))
    wall = np.array(wall, np.float32) * 0.35
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    edge = np.clip(np.minimum(np.minimum(x, W - 1 - x), np.minimum(y, H - 1 - y)) / 120, 0, 1)[..., None]
    bg = np.array(BG, np.float32)
    return bg + (wall - bg) * edge      # fades into the plain screen colour

def fire_frames(n_frames=48):
    """light layer (added on top of the background) for each frame"""
    S, R = 1.25, 131 / 1.25
    rng = np.random.default_rng(7)
    tabs = [rng.random((256, 256)).astype(np.float32) for _ in range(5)]

    def vnoise(t, u, v, pu, pv):
        iu = np.floor(u).astype(int); iv = np.floor(v).astype(int)
        fu = u - iu; fv = v - iv
        fu = fu * fu * (3 - 2 * fu); fv = fv * fv * (3 - 2 * fv)
        a0 = iu % pu; b = (iu + 1) % pu; c = iv % pv; d = (iv + 1) % pv
        return (t[c, a0] * (1 - fu) + t[c, b] * fu) * (1 - fv) + (t[d, a0] * (1 - fu) + t[d, b] * fu) * fv

    def fbm(ang, r, ph):   # seamless in angle and in time
        out = 0; amp = .5
        for o in range(5):
            pu = 12 << o; pv = 8 << o if o < 4 else 128
            sc = 0.028 * (1 << o)
            rows = max(1, int(round(pv * 0.5)))
            out = out + amp * vnoise(tabs[o], ang / (2 * np.pi) * pu + ph * (1 if o % 2 else -1) * (pu // 12),
                                     r * sc - ph * pv, pu, pv)
            amp *= .52
        return out

    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    dx, dy = x - CX, y - CY
    r = np.hypot(dx, dy) / S; ang = np.arctan2(dy, dx)
    up = np.clip(-dy / S / (r + 1e-3), 0, 1)
    pos = [0, .15, .35, .55, .75, .9, 1]
    cols = np.array([[0, 0, 0], [40, 2, 4], [140, 12, 8], [226, 62, 10], [255, 140, 30],
                     [255, 208, 110], [255, 244, 214]], np.float32)
    emb = [(rng.random() * 2 * np.pi, rng.random(), rng.uniform(75, 210), rng.uniform(-38, 38),
            rng.uniform(1.0, 2.2)) for _ in range(90)]
    edge = np.clip(np.minimum(np.minimum(x, W - 1 - x), np.minimum(y, H - 1 - y)) / 90.0, 0, 1)[..., None]
    order = list(COLORS[a.color][0])
    for n in range(n_frames):
        ph = n / n_frames
        n1 = fbm(ang + 0.35 * np.sin(r * 0.03), r, ph)
        n2 = fbm(ang + 2.1, r * 1.7, ph)
        h = 20 + 52 * up ** 1.5
        d = r - R + (n2 - .5) * 26
        body = np.where(d > 0, np.exp(-d / (h * (0.25 + 1.7 * n1 ** 2))), np.exp(-(d / 9.0) ** 2))
        v = body * np.clip((n1 - .22) * 2.6, 0, 1)
        v = np.clip(v * 1.12 + 0.30 * np.exp(-((r - R + (n1 - .5) * 10) / 3.5) ** 2), 0, 1)
        img = np.stack([np.interp(v, pos, cols[:, i]) for i in range(3)], -1).astype(np.float32)
        e = np.zeros((H, W, 3), np.float32)
        for start, off, rise, drift, sz in emb:
            t = (ph + off) % 1
            sx = CX + R * S * np.cos(start) + drift * t + 6 * np.sin(t * 9 + off * 7)
            sy = CY + R * S * np.sin(start) - rise * t
            k = (1 - t) * min(1, t * 6)
            cv2.circle(e, (int(sx * 16), int(sy * 16)), int(sz * 16), (255 * k, 150 * k, 50 * k),
                       -1, cv2.LINE_AA, 4)
        img = img + e + cv2.GaussianBlur(e, (0, 0), 4) * 1.2
        img = img + cv2.GaussianBlur(img, (0, 0), 14) * 0.45
        yield (img * edge)[..., order]

def middle(pil, ph):
    """your picture or symbol inside the ring"""
    if a.image:
        size = 184
        pic = ImageOps.fit(Image.open(a.image).convert("RGBA"), (size, size))
        mask = Image.new("L", (size * 4, size * 4), 0)
        ImageDraw.Draw(mask).ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
        mask = mask.resize((size, size), Image.LANCZOS)
        alpha = Image.composite(pic.getchannel("A"), Image.new("L", (size, size), 0), mask)
        pil.paste(pic, (CX - size // 2, CY - size // 2), alpha)
    else:
        d = ImageDraw.Draw(pil)
        glow = 0.85 + 0.15 * np.sin(2 * np.pi * ph * 2)
        d.text((CX, CY), a.symbol, font=fit(d, a.symbol, 130, 190, cjk=True), anchor="mm",
               fill=tuple(int(c * glow) for c in (248, 226, 214)))

def captions(pil):
    d = ImageDraw.Draw(pil)
    title = " ".join(a.title)
    d.text((W // 2, 470), title, font=fit(d, title, 34, 760), anchor="mm", fill=(243, 221, 225))
    d.text((W // 2, 552), a.subtitle, font=fit(d, a.subtitle, 17, 760), anchor="mm", fill=(232, 131, 125))

def source_images(path):
    path = Path(path).expanduser()
    if path.is_dir():
        files = sorted((f for f in path.iterdir() if f.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp")),
                       key=lambda f: [int(s) if s.isdigit() else s for s in re.split(r"(\d+)", f.name)])
        ims = [Image.open(f).convert("RGBA") for f in files]
    else:
        ims = [f.convert("RGBA") for f in ImageSequence.Iterator(Image.open(path))]
    if not ims:
        sys.exit(f"No images found in {path}")
    if len(ims) > MAX_FRAMES:
        ims = [ims[i * len(ims) // MAX_FRAMES] for i in range(MAX_FRAMES)]
    return ims

def build():
    base = backdrop()
    if a.source:
        for im in source_images(a.source):
            im = ImageOps.contain(im, (720, 420))
            pil = Image.fromarray(base.astype(np.uint8))
            pil.paste(im, (CX - im.width // 2, 225 - im.height // 2), im)
            captions(pil)
            yield pil
    else:
        for n, light in enumerate(fire_frames()):
            pil = Image.fromarray(np.clip(base + light, 0, 255).astype(np.uint8))
            middle(pil, n / 48)
            captions(pil)
            yield pil

out = Path(a.out).expanduser()
out.mkdir(parents=True, exist_ok=True)
frames = [f.quantize(256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
          for f in build()]
for old in out.glob("frame-*.png"):
    old.unlink()
for i, f in enumerate(frames):
    f.save(out / f"frame-{i}.png")
Image.new("RGB", (4, 4), (42, 27, 33)).save(out / "trough.png")
Image.new("RGB", (4, 4), COLORS[a.color][1]).save(out / "fill.png")
stock = Path(__file__).resolve().parent.parent / "theme"
for name in ("shinobi.script", "shinobi.plymouth"):
    if not (out / name).exists():
        shutil.copy(stock / name, out / name)
script = out / "shinobi.script"
script.write_text(re.sub(r"count = \d+;", f"count = {len(frames)};", script.read_text()))
if a.preview:
    frames[0].save(a.preview, save_all=True, append_images=frames[1:], duration=80, loop=0)
print(f"{len(frames)} frames written to {out}. Install with: sudo bash install.sh")
