# Generate AngelCode BMFont (text) + PNG atlas for Connect IQ custom fonts
import sys
from PIL import Image, ImageDraw, ImageFont
def build(ttf, size, chars, out_base, stroke=0, pad=2):
    f = ImageFont.truetype(ttf, size)
    # cap top reference so the line box hugs digit height (good vertical centering)
    ref = f.getbbox('0', anchor='ls')  # relative to baseline
    cap_top, base = ref[1], 0
    glyphs = []
    for ch in chars:
        W = size*2+stroke*4; H = size*2+stroke*4
        im = Image.new('L', (W, H), 0); d = ImageDraw.Draw(im)
        ox, oy = stroke*2+size//4, size+stroke*2   # baseline origin
        if stroke:
            d.text((ox, oy), ch, font=f, fill=0, stroke_width=stroke, stroke_fill=255, anchor='ls')
        else:
            d.text((ox, oy), ch, font=f, fill=255, anchor='ls')
        bb = im.getbbox()
        adv = round(f.getlength(ch)) + stroke*2
        if bb is None:
            glyphs.append((ch, None, 0, 0, adv)); continue
        crop = im.crop(bb)
        glyphs.append((ch, crop, bb[0]-ox+stroke, bb[1]-(oy+cap_top-stroke), adv))
    # pack in one row-wrapped atlas
    maxw = 512; x = y = 0; rowh = 0; places = []
    for g in glyphs:
        c = g[1]
        if c is None: places.append((0,0)); continue
        if x + c.width + pad > maxw: x = 0; y += rowh + pad; rowh = 0
        places.append((x, y)); x += c.width + pad; rowh = max(rowh, c.height)
    H = y + rowh + pad
    atlas = Image.new('RGBA', (maxw, H), (0,0,0,0))
    for g, p in zip(glyphs, places):
        if g[1] is None: continue
        white = Image.new('RGBA', g[1].size, (255,255,255,255)); white.putalpha(g[1])
        atlas.paste(white, p)
    png = out_base.split('/')[-1] + '.png'
    atlas.save(out_base + '.png')
    lh = (base - cap_top) + stroke*2
    lines = [f'info face="custom" size={size} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1',
             f'common lineHeight={lh} base={lh - stroke} scaleW={maxw} scaleH={H} pages=1 packed=0',
             f'page id=0 file="{png}"', f'chars count={len(glyphs)}']
    for g, p in zip(glyphs, places):
        ch, c, xo, yo, adv = g
        w, h = (c.width, c.height) if c else (0, 0)
        lines.append(f'char id={ord(ch)} x={p[0]} y={p[1]} width={w} height={h} xoffset={xo} yoffset={yo} xadvance={adv} page=0 chnl=15')
    open(out_base + '.fnt', 'w').write('\n'.join(lines) + '\n')
    print(out_base, 'lineHeight', lh, 'atlas', maxw, H)
if __name__ == '__main__':
    ttf, size, chars, out, stroke = sys.argv[1], int(sys.argv[2]), sys.argv[3], sys.argv[4], int(sys.argv[5])
    build(ttf, size, chars, out, stroke)
