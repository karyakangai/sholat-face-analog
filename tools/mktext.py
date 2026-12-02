# Bitmap text fonts (Roboto Condensed Bold) for devices without vector fonts
import sys, re
sys.path.insert(0, 'tools')
import mkfont
from PIL import ImageFont
TTF = '/usr/share/fonts/truetype/google-fonts/ofl/roboto/Roboto[wdth,wght].ttf'
_orig = ImageFont.truetype
def cond(path, size):
    f = _orig(path, size); f.set_variation_by_axes([700, 75]); return f
mkfont.ImageFont.truetype = cond
UP = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:, '
CH = {'RingFont': UP, 'RingNextFont': UP, 'HijriFont': UP, 'CountFont': UP + 'jmlau', 'CountSFont': UP + 'jmlau'}
SIZES = {'RingFont': 19, 'RingNextFont': 22, 'CountFont': 32, 'CountSFont': 28, 'HijriFont': 17}
dirs = {260: 'resources'}
for w in (218, 240, 280, 360, 390, 416, 454): dirs[w] = f'resources-round-{w}x{w}'
for w, d in dirs.items():
    s = w / 260
    for name, px in SIZES.items():
        fn = re.sub(r'(?<!^)([A-Z])', r'_\1', name).lower()
        mkfont.build(TTF, int(px * s + 0.5), CH[name], f'{d}/fonts/{fn}', 0)
    x = open(f'{d}/fonts/fonts.xml').read()
    x = re.sub(r'\s*<font id="(RingFont|RingNextFont|CountFont|CountSFont|HijriFont)"[^>]*/>', '', x)
    add = ''.join(f'\n    <font id="{n}" filename="{re.sub(r"(?<!^)([A-Z])", r"_\1", n).lower()}.fnt" antialias="true"/>' for n in SIZES)
    x = x.replace('\n</fonts>', add + '\n</fonts>')
    open(f'{d}/fonts/fonts.xml', 'w').write(x)
