from pathlib import Path
from PIL import Image, ImageDraw
import json, random, hashlib
ROOT=Path(__file__).resolve().parent
m=json.loads((ROOT/'manifest.json').read_text())
P=set(m['palette']); rng=random.Random(21)
bg=Image.new('RGBA',(180,180),'#F1D1A5'); d=ImageDraw.Draw(bg)
def rect(b,c): d.rectangle(b,fill=c)
def line(b,c,w=1): d.line(b,fill=c,width=w)
def poly(b,c): d.polygon(b,fill=c)
# Quiet repeating wallpaper: widely spaced, low contrast, no new movable objects.
for y in range(13,126,12):
 for x in range(5+(y//12%2)*8,180,16):
  line((x,y-1,x,y+1),'#E6BD91'); line((x-1,y,x+1,y),'#E6BD91')
rect((0,0,179,2),'#E6BD91');rect((0,3,179,4),'#F9E1BA')
# Baseboard with thin highlight, defined floor plane.
rect((0,126,179,133),'#A17B58');rect((0,126,179,127),'#C5A079');rect((0,132,179,133),'#785D4A')
# Wooden floor: receding plank courses; deliberately subdued compared with furniture.
rows=[134,141,150,162,179]
for j,(a,b) in enumerate(zip(rows,rows[1:])):
 rect((0,a,179,b),'#C5A079' if j%2==0 else '#E6BD91')
 for x in range(-35+(j%2)*18,180,40):
  x1=max(0,x); x2=min(179,x+39)
  if x1>x2: continue
  rect((x1,a+1,x2,max(a+1,b-1)),rng.choice(['#C5A079','#C5A079','#E6BD91']))
  if x>=0: line((x,a,x,b),'#A17B58')
  for _ in range(3):
   gx=rng.randrange(x1,x2+1); gy=rng.randrange(a+2,b) if b-a>2 else a+1
   line((gx,gy,min(x2,gx+rng.randrange(3,12)),gy),'#A17B58' if rng.random()<.35 else '#C5A079')
 line((0,b,179,b),'#A17B58')
# Window recess, framed view and curtain rods. Bounds match prior composition.
rect((13,19,68,81),'#E6BD91');rect((14,18,66,78),'#65352D');rect((16,20,64,76),'#A55030');rect((18,22,62,74),'#79B4BC')
rect((18,22,62,33),'#B2D4CB');rect((24,29,36,30),'#FFF8E5');rect((27,27,33,31),'#FFF8E5');rect((50,34,59,35),'#FFF1C9')
poly([(18,58),(29,43),(37,48),(47,37),(62,53),(62,74),(18,74)],'#8DB34D')
poly([(18,63),(29,52),(39,65),(52,49),(62,56),(62,74),(18,74)],'#6D943D')
poly([(18,69),(27,58),(39,69),(48,60),(62,64),(62,74),(18,74)],'#527638')
rect((45,61,54,70),'#FFF1C9');poly([(43,61),(49,55),(56,61)],'#C35C31');rect((48,65,50,70),'#65352D');rect((52,63,53,65),'#548C9A')
# Frame, highlights and projecting sill.
rect((38,20,42,76),'#65352D');rect((38,21,39,75),'#A55030');rect((16,45,64,49),'#65352D');rect((17,45,63,46),'#A55030');rect((12,77,68,80),'#85432E');rect((12,77,68,77),'#C5A079');rect((13,80,67,80),'#65352D')
rect((9,15,71,17),'#65352D');line((10,15,70,15),'#A55030');rect((8,14,10,18),'#85432E');rect((70,14,72,18),'#85432E')
for x in (12,57):
 poly([(x,18),(x+11,18),(x+10,46),(x+12,78),(x-2,78),(x,45)],'#E6BD91')
 poly([(x+2,19),(x+9,19),(x+8,46),(x+10,76),(x,76),(x+2,45)],'#FFF1C9')
 line((x+4,20,x+3,44,x+5,75),'#FFF8E5');line((x+8,20,x+7,43,x+8,75),'#E6BD91')
 rect((x,68,x+9,69),'#C6413E');rect((x,73,x+10,74),'#C6413E')
 for xx in range(x+1,x+10,4): rect((xx,70,xx+1,72),'#E15B4D')
# Fixed background remains free of furniture; no baked furniture shadows.
bg.save(ROOT/'room_background_refined.png')
room=bg.copy()
for n in ['poster','shelf','sofa','plant','lamp','figurine']:
 x,y=m['placements_anchor_xy'][n]; ax,ay=m['sprites'][n]['anchor']; room.alpha_composite(Image.open(ROOT/'sprites'/f'{n}.png').convert('RGBA'),(x-ax,y-ay))
room.save(ROOT/'room_composite_native.png');room.resize((720,720),Image.Resampling.NEAREST).save(ROOT/'room_composite_4x.png')
# Validate exact palette membership, opaque background, binary alpha, canvas size.
for im in [bg,room]:
 assert im.size==(180,180) and im.getchannel('A').getextrema()==(255,255)
 assert {'#%02X%02X%02X'%p[:3] for p in im.getdata()}<=P
print('Validated palette, alpha and size:',hashlib.sha256(room.tobytes()).hexdigest())
