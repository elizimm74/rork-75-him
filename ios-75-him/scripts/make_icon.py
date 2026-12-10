from PIL import Image, ImageDraw, ImageFont
S=4096; K=S/1024; sc=1.85
BG=(250,247,242); INK=(17,17,17); TORSO=(120,117,112)
im=Image.new('RGB',(S,S),BG); d=ImageDraw.Draw(im)
def T(p): return ((p[0]-277)*sc+512)*K, ((p[1]-277)*sc+512)*K
W=int(24*K)
def bez(pts,n=40):
    # pts: polyline control points; quadratic/cubic by size
    out=[]
    for i in range(n+1):
        t=i/n; q=pts
        while len(q)>1: q=[((1-t)*a[0]+t*b[0],(1-t)*a[1]+t*b[1]) for a,b in zip(q,q[1:])]
        out.append(q[0])
    return out
def stroke(path):
    pts=[T(p) for p in path]
    r=W/2
    for a,b in zip(pts,pts[1:]):
        n=max(2,int(max(abs(a[0]-b[0]),abs(a[1]-b[1]))/(r/3)))
        for i in range(n+1):
            x=a[0]+(b[0]-a[0])*i/n; y=a[1]+(b[1]-a[1])*i/n
            d.ellipse([x-r,y-r,x+r,y+r],fill=TORSO)
def both(path):
    stroke(path); stroke([(554-x,y) for x,y in path])
both(bez([(237,115),(237,150),(225,162),(190,168)])+bez([(190,168),(125,175),(106,230),(106,300)])[1:]+[(106,435)])
both(bez([(190,180),(235,180),(260,188),(270,193)]))
both(bez([(167,235),(165,290),(230,300),(272,290)]))
both(bez([(170,292),(158,330),(150,360)])+[(150,440)])
both([(170,292),(188,440)])
both([(230,322),(230,385)]+bez([(230,385),(232,410),(245,415)])[1:])
both([(230,350),(272,350)]); both([(238,382),(272,382)])
stroke([(277,315),(277,415)])
f=ImageFont.truetype('App75Him/Fonts/PlayfairDisplay.ttf',int(380*K))
try: f.set_variation_by_axes([900])
except Exception: pass
t="75"; bb=d.textbbox((0,0),t,font=f)
x=512*K-(bb[0]+bb[2])/2; y=450*K-(bb[1]+bb[3])/2
d.text((x,y),t,font=f,fill=BG,stroke_width=int(10*K),stroke_fill=BG)
d.text((x,y),t,font=f,fill=INK)
im=im.resize((1024,1024),Image.LANCZOS)
im.save('App75Him/Assets.xcassets/AppIcon.appiconset/icon.png'); im.save('/home/user/.tmp/icon.png')
