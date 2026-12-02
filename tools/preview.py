from PIL import Image, ImageDraw, ImageFont
import math, sys
SP=50;DY=44;TY=106;CY=161;NF=29;HY=236
FIELDS=[(72,203,'72',''),(120,203,'82%',''),(170,203,'6,412','')]
S=4; W=260*S
ROBO='/usr/share/fonts/truetype/google-fonts/ofl/roboto/Roboto[wdth,wght].ttf'
BEBAS='/home/claude/fonts/BebasNeue-Regular.ttf'
def rc(size):
    f=ImageFont.truetype(ROBO,size*S); f.set_variation_by_axes([700,75]); return f
def beb(size): return ImageFont.truetype(BEBAS,size*S)
ACC=(0,0xAA,0x55); CREAM=(0xFF,0xFF,0xAA); WHITE=(255,255,255); GRAY=(0x55,0x55,0x55); LG=(0xAA,0xAA,0xAA)
def ctext(d,x,y,t,f,c,anchor='mm'): d.text((x*S,y*S),t,font=f,fill=c,anchor=anchor)
def radial(img,cx,cy,r,ang,text,f,col):
    # draw text centered at angle ang (deg ccw from 3 o'clock), clockwise reading if top half
    d=ImageDraw.Draw(img)
    widths=[f.getlength(ch)/S for ch in text]; total=sum(widths)
    bottom = math.sin(math.radians(ang))<-0.2
    # arc length per char
    a = math.radians(ang) + (total/2)/r * (1 if not bottom else -1)
    for ch,w in zip(text,widths):
        da=(w/2)/r
        a += -da if not bottom else da
        x=cx+r*math.cos(a); y=cy-r*math.sin(a)
        rot = math.degrees(a)-90 if not bottom else math.degrees(a)+90
        ci=Image.new('L',(int(w*S)+40,int(f.size*1.4)),0); ImageDraw.Draw(ci).text((ci.width/2,ci.height/2),ch,font=f,fill=255,anchor='mm')
        ci=ci.rotate(rot,expand=True,resample=Image.BICUBIC)
        img.paste(Image.new('RGB',ci.size,col),(int(x*S-ci.width/2),int(y*S-ci.height/2)),ci)
        a += -da if not bottom else da
def render(out, style='solid', acc=ACC, tcol=None):
    tc=tcol or CREAM
    img=Image.new('RGB',(W,W),(0,0,0)); d=ImageDraw.Draw(img)
    c=130
    # progress ring
    d.ellipse([ (c-128)*S,(c-128)*S,(c+128)*S,(c+128)*S],outline=(0x30,0x30,0x30),width=3*S)
    frac=(13*60+24-(11*60+39))/((15*60+3)-(11*60+39))
    d.arc([(c-128)*S,(c-128)*S,(c+128)*S,(c+128)*S],-90,-90+360*frac,fill=acc,width=4*S)
    labels=[('SUB 04:03',90+2*SP,LG),('DZU 11:39',90+SP,LG),('ASH 15:03',90,acc),('MAG 17:52',90-SP,LG),('ISY 19:06',90-2*SP,LG)]
    for t,a,col in labels:
        radial(img,c,c,114,a,t,rc(19 if a!=90 else 22),col)
    d=ImageDraw.Draw(img)
    DATE='MINGGU, 22 NOV' if rc(22).getlength('MINGGU, 22 NOV')/S<=124 else 'MIN, 22 NOV'
    ctext(d,130,DY,DATE,rc(22),WHITE)
    tf=beb(int(sys.argv[1]) if len(sys.argv)>1 else 120)
    if style=='outline':
        d.text((130*S,TY*S),'13:24',font=tf,fill=(0,0,0),anchor='mm',stroke_width=3*S,stroke_fill=tc)
    else:
        ctext(d,130,TY,'13:24',tf,tc)
    ctext(d,130,CY,'ASHAR 1j 39m',rc(32),acc)
    # data row
    nf=beb(NF)
    vals=['72','82%','6,412']; gap=10; dotw=9
    ws=[nf.getlength(v)/S for v in vals]; tot=sum(ws)+3*dotw+2*gap
    x=130-tot/2; y=193
    def circ(cx_,cy_,r): d.ellipse([(cx_-r)*S,(cy_-r)*S,(cx_+r)*S,(cy_+r)*S],fill=acc)
    def ell(cx_,cy_,a,b): d.ellipse([(cx_-a)*S,(cy_-b)*S,(cx_+a)*S,(cy_+b)*S],fill=acc)
    def icon(i,x,y):
        if i==0:
            circ(x+3.5,y-2,3.5); circ(x+9.5,y-2,3.5); d.polygon([(x*S,(y-1)*S),((x+13)*S,(y-1)*S),((x+6.5)*S,(y+6.5)*S)],fill=acc)
        elif i==1:
            d.rectangle([x*S,(y-5)*S,(x+11)*S,(y+5)*S],outline=acc,width=int(1.3*S)); d.rectangle([(x+11)*S,(y-2)*S,(x+13)*S,(y+2)*S],fill=acc)
            d.rectangle([(x+2)*S,(y-3)*S,(x+2+0.82*7)*S,(y+3)*S],fill=acc)
        else:
            ell(x+3,y-1,2.2,4); circ(x+3,y+5,2); ell(x+9,y-3,2.2,4); circ(x+9,y+3,2)
    iconW=13; gap=9
    ws=[nf.getlength(v)/S for v in vals]; tot=sum(ws)+3*(iconW+2)+2*gap; x=130-tot/2
    for k,(v,w) in enumerate(zip(vals,ws)):
        icon(k,x,y); x+=iconW+2
        ctext(d,x,y,v,nf,WHITE,'lm'); x+=w+gap
    radial(img,c,c,115,270,'11 JUMADIL AKHIR 1448',rc(17),LG); d=ImageDraw.Draw(img)
    # mask circle
    m=Image.new('L',(W,W),0); ImageDraw.Draw(m).ellipse([0,0,W-1,W-1],fill=255)
    bg=Image.new('RGB',(W+40*S,W+40*S),(40,40,40)); bg.paste(img,(20*S,20*S),m)
    bg.resize(((260+40)*2,(260+40)*2),Image.LANCZOS).save(out)

render('/home/claude/preview/a.png')
render('/home/claude/preview/b.png','outline')
render('/home/claude/preview/c.png','solid',(0xFF,0xAA,0x00),(255,255,255))
ims=[Image.open(f'/home/claude/preview/{x}.png') for x in 'abc']
W2=sum(i.width for i in ims); out=Image.new('RGB',(W2,ims[0].height),(40,40,40))
x=0
for i in ims: out.paste(i,(x,0)); x+=i.width
out.save('/home/claude/preview/SholatAnalog_preview.png')
