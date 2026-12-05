from pathlib import Path
from PIL import Image, ImageDraw
import numpy as np
import json, sys
ROOT=Path(__file__).resolve().parent
SOURCE=Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'source_sheet.png'
OUT=ROOT/'sprites'; OUT.mkdir(exist_ok=True)
# Regions are hand-reviewed, non-overlapping, in the original 1536x1024 atlas.
# Dimensions are candidate logical sprite canvases, not generator metadata.
SPECS={
 'sofa':((35,110,590,465),(82,49),'floor',(41,48)),
 'shelf':((630,220,1020,370),(53,17),'wall',(26,0)),
 'plant':((1100,75,1450,470),(25,29),'floor_or_shelf',(12,28)),
 'lamp':((180,525,415,980),(24,50),'floor',(12,49)),
 'poster':((610,530,950,960),(33,42),'wall',(16,0)),
 'figurine':((1080,640,1425,900),(21,15),'shelf',(10,14)),
}
# Candidate shared palette, with explicit warm, green, purple and blue ramps.
HEX='291b25 3c2530 512a2b 65352d 85432e a55030 c35c31 e16c37 f58a3c ffa94e ffc969 ffe198 fff1c9 fff8e5 a12f32 c6413e e15b4d f17e65 873d50 5b345b 75447b 94609b b887b0 303d30 3d592f 527638 6d943d 8db34d b8cd65 d9e18a 3c6473 548c9a 79b4bc b2d4cb 785d4a a17b58 c5a079 e6bd91 f1d1a5 f9e1ba 372827 9c5d3e'.split()
PAL=np.array([tuple(bytes.fromhex(h)) for h in HEX],dtype=np.int32)

def quantize(im):
 a=np.array(im.convert('RGBA')); mask=a[:,:,3]>=128
 rgb=a[:,:,:3].astype(np.int32); d=((rgb[:,:,None,:]-PAL[None,None,:,:])**2).sum(axis=3); idx=d.argmin(axis=2)
 out=np.zeros_like(a);out[mask,:3]=PAL[idx[mask]];out[mask,3]=255
 return Image.fromarray(out,'RGBA')

def extract(sheet,box,size):
 crop=sheet.crop(box); a=np.array(crop); a[:,:,3]=np.where(a[:,:,3]>=128,255,0); a[a[:,:,3]==0,:3]=0
 crop=Image.fromarray(a,'RGBA'); crop=crop.crop(crop.getbbox())
 # Use box area resampling once, then binary alpha and shared palette; no smoothing at display time.
 return quantize(crop.resize(size,Image.Resampling.BOX))

sheet=Image.open(SOURCE).convert('RGBA'); assert sheet.size==(1536,1024)
manifest={}; sprites={}
for n,(box,size,surface,pivot) in SPECS.items():
 im=extract(sheet,box,size); im.save(OUT/(n+'.png')); sprites[n]=im
 a=np.array(im); colors=np.unique(a[a[:,:,3]>0,:3],axis=0)
 assert set(np.unique(a[:,:,3])).issubset({0,255}) and len(colors)<=len(PAL)
 manifest[n]={'file':'sprites/'+n+'.png','size':size,'anchor':pivot,'surface':surface,'source_crop':box,'colors_used':len(colors),'status':'experimental_unapproved'}
# Original procedural static background: no movable objects baked in.
bg=Image.new('RGBA',(180,180),'#f1d1a5');d=ImageDraw.Draw(bg)
d.rectangle((0,0,179,132),fill='#f1d1a5');d.rectangle((0,0,179,5),fill='#e6bd91')
d.rectangle((0,128,179,133),fill='#a17b58');d.rectangle((0,134,179,179),fill='#c5a079')
for y in [145,158,172]:
 d.line((0,y,179,y),fill='#a17b58')
 for x in range((y*7)%29,180,38):d.line((x,y-11,x,y),fill='#a17b58')
d.rectangle((14,18,66,78),fill='#65352d');d.rectangle((17,21,63,75),fill='#79b4bc')
d.rectangle((19,23,61,45),fill='#79b4bc');d.rectangle((25,28,40,31),fill='#fff8e5');d.rectangle((29,25,36,33),fill='#fff8e5')
d.polygon([(18,62),(34,38),(45,53),(57,39),(63,47),(63,74),(18,74)],fill='#6d943d')
d.polygon([(18,66),(30,52),(45,69),(63,50),(63,74),(18,74)],fill='#527638')
d.rectangle((42,59,51,69),fill='#fff1c9');d.polygon([(40,59),(46,53),(53,59)],fill='#c35c31');d.rectangle((46,64,48,69),fill='#65352d')
d.rectangle((39,20,42,76),fill='#85432e');d.rectangle((16,46,64,49),fill='#85432e');d.rectangle((12,77,68,80),fill='#85432e')
d.rectangle((9,15,71,17),fill='#65352d')
for x in [12,57]:
 d.polygon([(x,18),(x+12,18),(x+10,46),(x+13,79),(x-2,79),(x,46)],fill='#fff1c9');d.line((x+3,20,x+2,76),fill='#e6bd91',width=2);d.rectangle((x,68,x+10,70),fill='#c6413e')
# The shelf is deliberately fixed for the first slice, but remains a separate sprite.
bg.save(ROOT/'room_background.png')
placements={'shelf':(26+118,78),'poster':(91,24),'sofa':(85,153),'plant':(20,157),'lamp':(158,155),'figurine':(145,77)}
room=bg.copy()
for n in ['poster','shelf','sofa','plant','lamp','figurine']:
 x,y=placements[n]; ax,ay=manifest[n]['anchor']; room.alpha_composite(sprites[n],(x-ax,y-ay))
room.save(ROOT/'room_composite_native.png'); room.resize((720,720),Image.Resampling.NEAREST).save(ROOT/'room_composite_4x.png')
# 360px logical portrait canvas; room at 2x, no UI implementation implied.
phone=Image.new('RGB',(360,640),'#fff1c9');phone.paste(room.resize((360,360),Image.Resampling.NEAREST),(0,100)); pd=ImageDraw.Draw(phone);pd.rectangle((0,0,359,99),fill='#f9e1ba');pd.rectangle((0,460,359,639),fill='#f9e1ba');phone.save(ROOT/'phone_scale_preview.png')
(ROOT/'manifest.json').write_text(json.dumps({'source':'ChatGPT generated concept sheet; exact model/seed not exposed; commercial review pending','palette':['#'+h.upper() for h in HEX],'room_size':[180,180],'sprites':manifest,'placements_anchor_xy':placements},indent=2))
print(json.dumps(manifest,indent=2))
