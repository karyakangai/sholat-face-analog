# Preview of the no-vector-font fallback layout (upright glyphs on arc)
from PIL import Image, ImageDraw, ImageFont
import math, sys
S=3; W=260*S; c=130
ROBO='/usr/share/fonts/truetype/google-fonts/ofl/roboto/Roboto[wdth,wght].ttf'
BEBAS='/home/claude/fonts/BebasNeue-Regular.ttf'
def rc(n):
    f=ImageFont.truetype(ROBO,n*S); f.set_variation_by_axes([700,75]); return f
ACC=(0,0xAA,0x55); CREAM=(0xFF,0xFF,0xAA); WHITE=(255,255,255); LG=(0xAA,0xAA,0xAA)
img=Image.new('RGB',(W,W)); d=ImageDraw.Draw(img)
def T(x,y,t,f,col,a='mm'): d.text((x*S,y*S),t,font=f,fill=col,anchor=a)
def arc(t,f,ang,r,top,col):
    w=f.getlength(t)/S; a0=math.radians(ang); dr=-1 if top else 1; acc=-w/2
    for ch in t:
        cw=f.getlength(ch)/S; a=a0+dr*(acc+cw/2)/r; acc+=cw
        if ch!=' ': T(c+r*math.cos(a), c-r*math.sin(a), ch, f, col)
d.ellipse([(c-127)*S]*2+[(c+127)*S]*2,outline=(0x55,)*3,width=2*S)
d.arc([(c-127)*S]*2+[(c+127)*S]*2,-90,30,fill=ACC,width=5*S)
T(130,23,'ASHAR 15:03',rc(22),ACC)
T(130,46,'MINGGU, 22 NOV',rc(19),WHITE)
T(130,106,'13:24',ImageFont.truetype(BEBAS,120*S),CREAM)
T(130,161,'ASHAR 1j 39m',rc(32),ACC)
T(130,193,'72   82%   6,412',ImageFont.truetype(BEBAS,29*S),WHITE)
T(127,216,'DZU 11:39',rc(18),LG,'rm'); T(133,216,'MAG 17:52',rc(18),LG,'lm')
T(127,237,'SUB 04:03',rc(16),LG,'rm'); T(133,237,'ISY 19:06',rc(16),LG,'lm')
m=Image.new('L',(W,W)); ImageDraw.Draw(m).ellipse([0,0,W-1,W-1],fill=255)
bg=Image.new('RGB',(W,W),(40,40,40)); bg.paste(img,(0,0),m); bg.resize((390,390),Image.LANCZOS).save('/home/claude/preview/fb.png')
