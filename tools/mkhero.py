import math, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os
REPO=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W,H=1440,720
S=2  # supersample
w,h=W*S,H*S
ROBO='/usr/share/fonts/truetype/google-fonts/ofl/roboto/Roboto[wdth,wght].ttf'
def font(px,wght=700,wdth=100):
    f=ImageFont.truetype(ROBO,px*S)
    try: f.set_variation_by_axes([wght,wdth])
    except Exception: pass
    return f

# background: radial-ish dark green gradient
bg=Image.new('RGB',(w,h))
px=bg.load()
cx,cy=w*0.72,h*0.5
for y in range(0,h):
    for x in range(0,w,1):
        pass
grad=Image.new('L',(w,h))
gd=ImageDraw.Draw(grad)
R=int(w*0.75)
for r in range(R,0,-8):
    v=int(255*(1-r/R)**1.6)
    gd.ellipse([cx-r,cy-r,cx+r,cy+r],fill=v)
grad=grad.filter(ImageFilter.GaussianBlur(40))
base=Image.new('RGB',(w,h),(7,13,10))
glow=Image.new('RGB',(w,h),(16,52,34))
bg=Image.composite(glow,base,grad)

# faint 8-point star pattern
pat=Image.new('RGBA',(w,h),(0,0,0,0))
pd=ImageDraw.Draw(pat)
step=120*S
def star(cx,cy,r):
    for a0 in (0,45):
        pts=[]
        for k in range(4):
            a=math.radians(a0+90*k)
            pts.append((cx+r*math.cos(a),cy+r*math.sin(a)))
        # square rotated
        sq=[(cx+r*math.cos(math.radians(a0+45+90*k)),cy+r*math.sin(math.radians(a0+45+90*k))) for k in range(4)]
        pd.polygon(sq,outline=(120,200,150,22),width=2*S)
for gy in range(-1,h//step+2):
    for gx in range(-1,w//step+2):
        star(gx*step+(step//2 if gy%2 else 0),gy*step,step*0.32)
# fade pattern on left side so text stays clean
fade=Image.linear_gradient('L').rotate(90,expand=True).resize((w,h))  # 255 left -> 0 right? check
a=pat.split()[3]
a=Image.composite(a,Image.new('L',(w,h),0),fade)
pat.putalpha(a)
bg=bg.convert('RGBA'); bg.alpha_composite(pat)

def watch(path,size):
    im=Image.open(path).convert('RGB').resize((size,size),Image.LANCZOS)
    m=Image.new('L',(size*4,size*4),0)
    rr=size*4*0.478
    c=size*2
    ImageDraw.Draw(m).ellipse([c-rr,c-rr,c+rr,c+rr],fill=255)
    m=m.resize((size,size),Image.LANCZOS)
    out=Image.new('RGBA',(size,size),(0,0,0,0)); out.paste(im,(0,0),m)
    # bezel ring
    ring=Image.new('RGBA',(size,size),(0,0,0,0))
    rd=ImageDraw.Draw(ring)
    b=size*0.478
    rd.ellipse([size/2-b,size/2-b,size/2+b,size/2+b],outline=(60,66,62,255),width=max(2,int(size*0.012)))
    out.alpha_composite(ring)
    return out

def place(img,cx,cy,shadow=True):
    s=img.size[0]
    if shadow:
        sh=Image.new('RGBA',(s+200*S,s+200*S),(0,0,0,0))
        ImageDraw.Draw(sh).ellipse([100*S,100*S+20*S,100*S+s,100*S+s+20*S],fill=(0,0,0,170))
        sh=sh.filter(ImageFilter.GaussianBlur(28*S))
        bg.alpha_composite(sh,(int(cx-s/2-100*S),int(cy-s/2-100*S)))
    bg.alpha_composite(img,(int(cx-s/2),int(cy-s/2)))

big=int(540*S); small=int(380*S)
place(watch(f'{REPO}/store/screenshot-outline.png',small),900*S,400*S)
place(watch(f'{REPO}/store/screenshot-gold.png',small),1290*S,400*S)
place(watch(f'{REPO}/store/screenshot-solid.png',big),1095*S,360*S)

d=ImageDraw.Draw(bg)
GREEN=(34,197,94); TXT=(240,244,241); MUTED=(160,178,168); GOLD=(245,180,60)
x0=88*S
d.text((x0,150*S),'SHOLAT FACE',font=font(30,700,100),fill=GREEN,spacing=0)
d.text((x0,196*S),'Prayer times,',font=font(76,800,85),fill=TXT)
d.text((x0,280*S),'at a glance.',font=font(76,800,85),fill=TXT)
d.text((x0,388*S),'Islamic prayer-times watch face for Garmin',font=font(28,500,100),fill=MUTED)
d.text((x0,428*S),'Big countdown · Hijri date · 11 methods · Offline',font=font(28,500,100),fill=MUTED)
# pill
pf=font(26,700,100)
label='FREE  ·  42 Garmin watches'
tw=d.textlength(label,font=pf)
py=500*S
d.rounded_rectangle([x0,py,x0+tw+56*S,py+60*S],radius=30*S,fill=(12,40,26),outline=GREEN,width=2*S)
d.text((x0+28*S,py+30*S),label,font=pf,fill=TXT,anchor='lm')
d.text((x0,640*S),'karyakangai.com/sholat',font=font(22,500,100),fill=(110,130,118))

out=bg.convert('RGB').resize((W,H),Image.LANCZOS)
out.save(sys.argv[1],quality=92)
