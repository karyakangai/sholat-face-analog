"""Connect IQ Store assets for Sholat Face Analog.

Usage: python3 tools/mkstore.py [out_dir]   (default: store/)
Writes: screenshot-*.png (600x600), cover-500.jpg, store-icon-512.png, hero-1440x720.png.
Watch renders come from tools/preview.py (same geometry as the watch code).
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import preview as pv

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'store')
os.makedirs(OUT, exist_ok=True)
ROBO = pv.ROBO

# ---- screenshots 600x600 + cover ----
shots = {
    'normal': pv.render(13 * 60 + 10),
    'waktu-masuk': pv.render(15 * 60 + 8),
    'gold-malam': pv.render(22 * 60 + 8, pv.GOLD),
}
for n, im in shots.items():
    im.save(f'{OUT}/screenshot-{n}.png')
shots['normal'].resize((500, 500), Image.LANCZOS).save(f'{OUT}/cover-500.jpg', quality=92)

# ---- icon 512: green ring, minute track, crescent, hands, next-prayer marker ----
S = 4; N = 512 * S; C = N / 2
ic = Image.new('RGB', (N, N), (0, 0, 0)); d = ImageDraw.Draw(ic)
GREEN = (0x00, 0xAA, 0x55); CREAM = (0xFF, 0xFF, 0xAA)
d.ellipse([20 * S, 20 * S, N - 20 * S, N - 20 * S], outline=GREEN, width=28 * S)
for i in range(12):
    a = math.radians(i * 30); r0, r1 = 178 * S, 204 * S
    d.line([(C + r0 * math.sin(a), C - r0 * math.cos(a)), (C + r1 * math.sin(a), C - r1 * math.cos(a))],
           fill=(0xBB,) * 3, width=10 * S)
# crescent (two circles), lower-left
d.ellipse([C - 150 * S, C - 60 * S, C + 30 * S, C + 120 * S], fill=CREAM)
d.ellipse([C - 112 * S, C - 92 * S, C + 72 * S, C + 92 * S], fill=(0, 0, 0))
# next-prayer marker at ~3 o'clock (Ashar)
a = math.radians(92)
d.line([(C + 150 * S * math.sin(a), C - 150 * S * math.cos(a)), (C + 206 * S * math.sin(a), C - 206 * S * math.cos(a))],
       fill=GREEN, width=22 * S)
# hands at 1:20 (hour hand pointing into the green marker side)
def hand(t, ln, hw):
    r = math.radians(t); ux, uy = math.sin(r), -math.cos(r); nx, ny = -uy, ux
    pts = [(-20, -hw), (ln - 22, -hw), (ln, 0), (ln - 22, hw), (-20, hw)]
    return [(C + (p * ux + q * nx) * S, C + (p * uy + q * ny) * S) for p, q in pts]
for t, ln, hw in ((42, 120, 13), (144, 170, 9)):
    d.polygon(hand(t, ln + 6, hw + 6), fill=(0, 0, 0))
    d.polygon(hand(t, ln, hw), fill=(255, 255, 255))
d.ellipse([C - 18 * S, C - 18 * S, C + 18 * S, C + 18 * S], fill=GREEN)
d.ellipse([C - 7 * S, C - 7 * S, C + 7 * S, C + 7 * S], fill=(0, 0, 0))
ic.resize((512, 512), Image.LANCZOS).save(f'{OUT}/store-icon-512.png')

# ---- hero 1440x720 (same look as Sholat Face) ----
W, H, S2 = 1440, 720, 2
w, h = W * S2, H * S2
def font(px, wght=700, wdth=100):
    f = ImageFont.truetype(ROBO, px * S2)
    f.set_variation_by_axes([wght, wdth]); return f
grad = Image.new('L', (w, h)); gd = ImageDraw.Draw(grad)
cx, cy = w * 0.72, h * 0.5; R = int(w * 0.75)
for r in range(R, 0, -8):
    gd.ellipse([cx - r, cy - r, cx + r, cy + r], fill=int(255 * (1 - r / R) ** 1.6))
grad = grad.filter(ImageFilter.GaussianBlur(40))
bg = Image.composite(Image.new('RGB', (w, h), (16, 52, 34)), Image.new('RGB', (w, h), (7, 13, 10)), grad).convert('RGBA')
pat = Image.new('RGBA', (w, h), (0, 0, 0, 0)); pd = ImageDraw.Draw(pat); step = 120 * S2
for gy in range(-1, h // step + 2):
    for gx in range(-1, w // step + 2):
        x0, y0 = gx * step + (step // 2 if gy % 2 else 0), gy * step
        for a0 in (0, 45):
            sq = [(x0 + step * 0.32 * math.cos(math.radians(a0 + 45 + 90 * k)), y0 + step * 0.32 * math.sin(math.radians(a0 + 45 + 90 * k))) for k in range(4)]
            pd.polygon(sq, outline=(120, 200, 150, 22), width=2 * S2)
fade = Image.linear_gradient('L').rotate(90, expand=True).resize((w, h))
pat.putalpha(Image.composite(pat.split()[3], Image.new('L', (w, h), 0), fade))
bg.alpha_composite(pat)

def watch(im, size):
    im = im.crop((40, 40, 560, 560)).resize((size, size), Image.LANCZOS)  # face only
    m = Image.new('L', (size * 4, size * 4), 0); c = size * 2
    ImageDraw.Draw(m).ellipse([c - size * 2 + 4, c - size * 2 + 4, c + size * 2 - 4, c + size * 2 - 4], fill=255)
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0)); out.paste(im, (0, 0), m.resize((size, size), Image.LANCZOS))
    ImageDraw.Draw(out).ellipse([1, 1, size - 2, size - 2], outline=(60, 66, 62, 255), width=max(2, int(size * 0.014)))
    return out

def place(img, x, y):
    s = img.size[0]
    sh = Image.new('RGBA', (s + 200 * S2, s + 200 * S2), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([100 * S2, 120 * S2, 100 * S2 + s, 120 * S2 + s], fill=(0, 0, 0, 170))
    bg.alpha_composite(sh.filter(ImageFilter.GaussianBlur(28 * S2)), (int(x - s / 2 - 100 * S2), int(y - s / 2 - 100 * S2)))
    bg.alpha_composite(img, (int(x - s / 2), int(y - s / 2)))

place(watch(shots['waktu-masuk'], 380 * S2), 900 * S2, 400 * S2)
place(watch(shots['gold-malam'], 380 * S2), 1290 * S2, 400 * S2)
place(watch(shots['normal'], 540 * S2), 1095 * S2, 360 * S2)

d = ImageDraw.Draw(bg)
GR = (34, 197, 94); TXT = (240, 244, 241); MUTED = (160, 178, 168)
x0 = 88 * S2
d.text((x0, 150 * S2), 'SHOLAT FACE ANALOG', font=font(30), fill=GR)
d.text((x0, 196 * S2), 'Prayer times,', font=font(76, 800, 85), fill=TXT)
d.text((x0, 280 * S2), 'on your dial.', font=font(76, 800, 85), fill=TXT)
d.text((x0, 388 * S2), 'Analog Islamic watch face for Garmin', font=font(28, 500), fill=MUTED)
d.text((x0, 428 * S2), 'Prayer markers · Big countdown · Hijri · Offline', font=font(28, 500), fill=MUTED)
pf = font(26); label = 'FREE  ·  42 Garmin watches'; tw = d.textlength(label, font=pf); py = 500 * S2
d.rounded_rectangle([x0, py, x0 + tw + 56 * S2, py + 60 * S2], radius=30 * S2, fill=(12, 40, 26), outline=GR, width=2 * S2)
d.text((x0 + 28 * S2, py + 30 * S2), label, font=pf, fill=TXT, anchor='lm')
d.text((x0, 640 * S2), 'karyakangai.com/sholat', font=font(22, 500), fill=(110, 130, 118))
bg.convert('RGB').resize((W, H), Image.LANCZOS).save(f'{OUT}/hero-1440x720.png')
print('saved', OUT)
