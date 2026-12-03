"""PNG preview of the analog layout (mirrors SholatAnalogView.mc geometry, 260 px design).

Usage: python3 tools/preview.py [out_dir]
Renders: normal (13:24, Ashar next), "waktu masuk" (15:08), gold theme, AMOLED always-on.
Fonts: Roboto Condensed; data values in Bebas Neue if BEBAS (env) points to the TTF.
"""
from PIL import Image, ImageDraw, ImageFont
import math, os, sys

OUT = sys.argv[1] if len(sys.argv) > 1 else 'preview'
os.makedirs(OUT, exist_ok=True)
S = 4                     # supersampling
W = 260 * S
C = 130
ROBO = '/usr/share/fonts/truetype/google-fonts/ofl/roboto/Roboto[wdth,wght].ttf'
BEBAS = os.environ.get('BEBAS', '/home/claude/fonts/BebasNeue-Regular.ttf')  # data values on the watch

# Jakarta, 2 Dec 2026 (Kemenag), minutes of the day
P = [4*60+3, 11*60+41, 15*60+3, 17*60+52, 19*60+6]
TOMORROW_FAJR = 4*60+3
SUNRISE = 5*60+30
INIT = 'SDAMI'
NAMES = ['SUBUH', 'DZUHUR', 'ASHAR', 'MAGHRIB', 'ISYA']
GREEN = (0x00, 0xAA, 0x55); GOLD = (0xFF, 0xAA, 0x00)
WHITE = (255, 255, 255); BLACK = (0, 0, 0)


def rc(size, wght=700):
    f = ImageFont.truetype(ROBO, int(size * S)); f.set_variation_by_axes([wght, 75]); return f


def px(t, r): return C + r * math.sin(math.radians(t))
def py(t, r): return C - r * math.cos(math.radians(t))
def ang(m): return (m % 720) / 2.0


def line(d, t, r0, r1, col, w):
    d.line([(px(t, r0) * S, py(t, r0) * S), (px(t, r1) * S, py(t, r1) * S)], fill=col, width=int(w * S))


def text(d, x, y, s, f, col, anchor='mm'):
    d.text((x * S, y * S), s, font=f, fill=col, anchor=anchor)


def arc(d, r, t0, t1, col, w):
    # PIL angles: 0 = 3 o'clock, clockwise
    d.arc([(C - r) * S, (C - r) * S, (C + r) * S, (C + r) * S], t0 - 90, t1 - 90, fill=col, width=int(w * S))


def hand_poly(t, ln, tail, hw, tip, cx=C, cy=C):
    r = math.radians(t); ux, uy = math.sin(r), -math.cos(r); nx, ny = -uy, ux
    pts = [(-tail, -hw), (ln - tip, -hw), (ln, 0), (ln - tip, hw), (-tail, hw)]
    return [((cx + a * ux + b * nx) * S, (cy + a * uy + b * ny) * S) for a, b in pts]


def heart(d, x, y, col):
    for cx_ in (x + 3.5, x + 9.5):
        d.ellipse([(cx_ - 3.5) * S, (y - 5.5) * S, (cx_ + 3.5) * S, (y + 1.5) * S], fill=col)
    d.polygon([(x * S, (y - 1) * S), ((x + 13) * S, (y - 1) * S), ((x + 6.5) * S, (y + 6.5) * S)], fill=col)


def battery(d, x, y, col):
    d.rectangle([x * S, (y - 5) * S, (x + 11) * S, (y + 5) * S], outline=col, width=int(1.3 * S))
    d.rectangle([(x + 11) * S, (y - 2) * S, (x + 13) * S, (y + 2) * S], fill=col)
    d.rectangle([(x + 2) * S, (y - 3) * S, (x + 7) * S, (y + 3) * S], fill=col)


def steps(d, x, y, col):
    for ex, ey, cy_ in ((x + 3, y - 1, y + 5), (x + 9, y - 3, y + 3)):
        d.ellipse([(ex - 2.2) * S, (ey - 4) * S, (ex + 2.2) * S, (ey + 4) * S], fill=col)
        d.ellipse([(ex - 2) * S, (cy_ - 2) * S, (ex + 2) * S, (cy_ + 2) * S], fill=col)


def datafont(size=24):
    if os.path.exists(BEBAS):
        return ImageFont.truetype(BEBAS, int(size * S))
    return rc(20, 600)


def field(d, icon, val, x, y, align, acc):
    f = datafont(); w = 13 + 3 + f.getlength(val) / S
    x0 = x - w / 2 if align == 0 else (x if align == 1 else x - w)
    icon(d, x0, y, acc); text(d, x0 + 16, y, val, f, WHITE, 'lm')


def render(now, acc=GREEN, aod=False, dow='RABU', day=2):
    img = Image.new('RGB', (W, W), BLACK); d = ImageDraw.Draw(img)
    k = next((i for i in range(5) if P[i] > now), 5)
    ni = k % 5; nt = P[k] if k < 5 else TOMORROW_FAJR + 1440
    pi = (k + 4) % 5; pt = P[k - 1] if k > 0 else P[4] - 1440
    since = now - pt
    entered = 0 <= since < 15 and not (pi == 0 and now >= SUNRISE)
    hT = ((now // 60) % 12 * 60 + now % 60) / 2.0; mT = (now % 60) * 6.0

    if aod:
        ox, oy = ((now % 60) % 5 - 2) * 3, (((now % 60) // 5) % 3 - 1) * 3
        cx, cy = C + ox, C + oy
        t = ang(nt)
        d.line([((cx + 103 * math.sin(math.radians(t))) * S, (cy - 103 * math.cos(math.radians(t))) * S),
                ((cx + 121 * math.sin(math.radians(t))) * S, (cy - 121 * math.cos(math.radians(t))) * S)], fill=acc, width=3 * S)
        rem = nt - now; rs = f'{rem // 60}j {rem % 60}m' if rem >= 60 else f'{rem}m'
        text(d, cx, cy + 62, f'{NAMES[ni]} {rs}', rc(22), acc)
        for t, ln, tail, hw, tip in ((hT, 64, 12, 4.5, 9), (mT, 98, 14, 3.2, 10)):
            d.polygon(hand_poly(t, ln, tail, hw, tip, cx, cy), outline=(0x88,) * 3, width=S)
        d.ellipse([(cx - 4) * S, (cy - 4) * S, (cx + 4) * S, (cy + 4) * S], outline=(0x88,) * 3, width=S)
        return finish(img)

    # dial
    for i in range(60):
        t = i * 6
        if i % 5 == 0:
            line(d, t, 116, 128, acc if i == 0 else (0xBB,) * 3, 5 if i == 0 else 3)
        else:
            line(d, t, 123, 128, (0x55,) * 3, 1)
    # progress arc
    arc(d, 112, ang(pt), ang(nt) + (360 if ang(nt) < ang(pt) else 0), (0x33,) * 3, 3)
    if since >= 2:
        e = ang(now); e += 360 if e < ang(pt) else 0
        arc(d, 112, ang(pt), e, acc, 4)

    # markers: next 12 hours (+ the one that just started)
    def marker(t, idx, hi):
        a = ang(t)
        line(d, a, 103, 121, acc if hi else (0x99,) * 3, 5 if hi else 3)
        text(d, px(a, 93), py(a, 93), INIT[idx], rc(15), acc if hi else (0xAA,) * 3)
    for dd in (0, 1):
        for i in range(5):
            t = P[i] if dd == 0 else (TOMORROW_FAJR if i == 0 else P[i]) + 1440
            if now < t <= now + 720:
                marker(t, i, t == nt)
    if entered:
        marker(pt, pi, True)

    # text
    field(d, steps, '8,214', C, 60, 0, acc)
    text(d, C, 85, f'{dow}, {day} DES', rc(21), WHITE)
    text(d, C, 104, '22 JUMADIL AKHIR 1448', rc(15), (0x99,) * 3)
    field(d, heart, '72', 48, C, 1, acc)
    field(d, battery, '64%', 212, C, 2, acc)
    fn = rc(22)
    if entered:
        top = NAMES[pi]; big = 'MASUK' if since == 0 else f'{since}m lalu'
        w = fn.getlength(top) / S + 16; h = 26
        d.rounded_rectangle([(C - w / 2) * S, (165 - h / 2) * S, (C + w / 2) * S, (165 + h / 2) * S], 5 * S, fill=acc)
        text(d, C, 165, top, fn, BLACK)
    else:
        rem = nt - now; top = NAMES[ni]
        big = f'{rem // 60}j {rem % 60}m' if rem >= 60 else f'{rem}m'
        text(d, C, 165, top, fn, acc)
    for size in (42, 36, 30):
        fb = rc(size)
        if fb.getlength(big) / S <= 124:
            break
    text(d, C, 196, big, fb, WHITE)

    # hands
    for t, ln, tail, hw, tip in ((hT, 64, 12, 4.5, 9), (mT, 98, 14, 3.2, 10)):
        d.polygon(hand_poly(t, ln + 2, tail + 2, hw + 1.6, tip), fill=BLACK)
        d.polygon(hand_poly(t, ln, tail, hw, tip), fill=WHITE)
    for r, col in ((7, BLACK), (5, acc), (2, BLACK)):
        d.ellipse([(C - r) * S, (C - r) * S, (C + r) * S, (C + r) * S], fill=col)
    return finish(img)


def finish(img):
    m = Image.new('L', (W, W), 0); ImageDraw.Draw(m).ellipse([0, 0, W - 1, W - 1], fill=255)
    bg = Image.new('RGB', (W + 40 * S, W + 40 * S), (40, 40, 40)); bg.paste(img, (20 * S, 20 * S), m)
    return bg.resize(((260 + 40) * 2, (260 + 40) * 2), Image.LANCZOS)


if __name__ == '__main__':
    shots = [render(13 * 60 + 24), render(15 * 60 + 8), render(21 * 60 + 47, GOLD), render(13 * 60 + 24, aod=True)]
    names = ['normal', 'waktu_masuk', 'gold_malam', 'aod']
    for im, n in zip(shots, names):
        im.save(f'{OUT}/{n}.png')
    sheet = Image.new('RGB', (sum(i.width for i in shots), shots[0].height), (40, 40, 40))
    x = 0
    for im in shots:
        sheet.paste(im, (x, 0)); x += im.width
    sheet.save(f'{OUT}/SholatAnalog_preview.png')
    print('saved', OUT)
