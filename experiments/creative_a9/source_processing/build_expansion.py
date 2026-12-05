from pathlib import Path
from PIL import Image, ImageDraw
import numpy as np
import json, runpy, sys, hashlib
ROOT=Path(__file__).resolve().parent
# Use the existing processor unchanged, then extend the data only.
sys.argv=[str(ROOT/'build_preview.py')]
base=runpy.run_path(str(ROOT/'build_preview.py'))
extract=base['extract']; PAL=base['PAL']; sprites=base['sprites']; manifest=base['manifest']; bg=base['bg']; placements=base['placements']
sheet=Image.open(ROOT/'expansion_source.png').convert('RGBA')
assert sheet.size==(2172,724)
new_specs={
 'radio':((0,0,724,724),(24,19),'shelf',(12,18)),
 'crt_tv':((724,0,1448,724),(38,39),'shelf',(19,38)),
 'flower_vase':((1448,0,2172,724),(18,22),'shelf',(9,21)),
}
allowed={tuple(c) for c in PAL.tolist()}
for n,(box,size,surface,pivot) in new_specs.items():
 im=extract(sheet,box,size); im.save(ROOT/'sprites'/f'{n}.png'); sprites[n]=im
 a=np.array(im); visible=a[:,:,3]>0; colors=set(map(tuple,a[visible,:3].tolist()))
 assert set(np.unique(a[:,:,3]))=={0,255} and colors<=allowed
 assert im.size==size and 0<=pivot[0]<size[0] and 0<=pivot[1]<size[1]
 manifest[n]={'file':f'sprites/{n}.png','size':size,'anchor':pivot,'surface':surface,'source_crop':box,'colors_used':len(colors),'status':'experimental_unapproved'}
# Alternative shelf compositions: preserve original background and all other placed assets.
variants={
 'original':dict(placements),
 'radio_vase':{**{k:v for k,v in placements.items() if k!='figurine'},'radio':(132,77),'flower_vase':(155,77)},
 'television':{**{k:v for k,v in placements.items() if k!='figurine'},'crt_tv':(144,77)},
}
rooms=[]
for name,variant in variants.items():
 room=bg.copy()
 order=[n for n in ['poster','shelf','sofa','plant','lamp','figurine','radio','flower_vase','crt_tv'] if n in variant]
 for n in order:
  x,y=variant[n]; ax,ay=manifest[n]['anchor']; im=sprites[n]; left,top=x-ax,y-ay
  assert 0<=left and 0<=top and left+im.width<=180 and top+im.height<=180, (n,left,top)
  room.alpha_composite(im,(left,top))
 room.save(ROOT/f'variant_{name}.png'); rooms.append(room)
# Comparison at identical 3x integer scale.
comparison=Image.new('RGB',(180*3*3+24,180*3),'#fff1c9')
for i,room in enumerate(rooms):comparison.paste(room.resize((540,540),Image.Resampling.NEAREST),(i*552,0))
comparison.save(ROOT/'comparison.png')
# Show all nine sprites at a common 3x scale, preserving relative dimensions.
contact=Image.new('RGB',(3*100,3*66),'#f9e1ba');d=ImageDraw.Draw(contact)
for i,n in enumerate(['sofa','shelf','plant','lamp','poster','figurine','radio','crt_tv','flower_vase']):
 x,y=i%3*100,i//3*66
 d.rectangle((x+1,y+1,x+98,y+64),outline='#e6bd91')
 im=sprites[n];contact.paste(im,(x+(100-im.width)//2,y+(66-im.height)//2),im)
contact.resize((900,594),Image.Resampling.NEAREST).save(ROOT/'contact_sheet.png')
(ROOT/'expansion_manifest.json').write_text(json.dumps({'source':'ChatGPT Image Generation; second batch generated separately using prior visual context; model version and seed unavailable; commercial review pending','source_sha256':hashlib.sha256((ROOT/'expansion_source.png').read_bytes()).hexdigest(),'palette':base['HEX'],'new_sprites':{n:manifest[n] for n in new_specs},'variants':variants},indent=2))
print(json.dumps({n:manifest[n] for n in new_specs},indent=2))
