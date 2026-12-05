from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import json, random
OUT=Path(__file__).parent; SRC=OUT.parent/'cozy_art_refinement'; S=2
W,H=360,640
C={'bg':'#F9E1BA','paper':'#FFF1D2','ink':'#3C2530','muted':'#785D4A','line':'#C5A079','green':'#527638','greenlight':'#D9E18A','orange':'#C35C31','cream':'#FFF8E5','purple':'#5B345B'}
reg='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'; bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'; serif='/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'
M=json.loads((SRC/'manifest.json').read_text()); sprites={k:Image.open(SRC/v['file']).convert('RGBA') for k,v in M['sprites'].items()}
background=Image.open(SRC/'room_background_refined.png').convert('RGBA')
board=Image.open(OUT.parent/'a_detailed_polished_pixel_art_character_portrait.png').convert('RGB')
portraits={'Davi':board.crop((24,101,260,325)), 'Dona Nataliana':board.crop((18,348,265,573))}
def box(im, xy, fill, outline=None,r=0,w=1):
 d=ImageDraw.Draw(im); x,y,X,Y=map(int,xy)
 def poly(x,y,X,Y,k):
  return [(int(a*S),int(b*S)) for a,b in [(x+k,y),(X-k,y),(X-k,y+1),(X-1,y+1),(X-1,y+k),(X,y+k),(X,Y-k),(X-1,Y-k),(X-1,Y-1),(X-k,Y-1),(X-k,Y),(x+k,Y),(x+k,Y-1),(x+1,Y-1),(x+1,Y-k),(x,Y-k),(x,y+k),(x+1,y+k),(x+1,y+1),(x+k,y+1)]]
 if not r:
  d.rectangle(tuple(v*S for v in (x,y,X,Y)),fill=fill,outline=outline,width=w*S);return
 k=min(4,max(2,r//2));
 if outline:
  d.polygon(poly(x,y,X,Y,k),fill=outline); d.polygon(poly(x+w,y+w,X-w,Y-w,max(1,k-w)),fill=fill)
 else:d.polygon(poly(x,y,X,Y,k),fill=fill)
 # restrained corner bevel, pixel-aligned
 if r>=7 and X-x>=60 and Y-y>=30:
  hi='#79954F' if fill==C['green'] else '#FFF8E5'
  lo='#354D29' if fill==C['green'] else '#A17B58'
  d.line(( (x+k+2)*S,(y+2)*S,(X-k-2)*S,(y+2)*S),fill=hi,width=S)
  d.line(((x+k+2)*S,(Y-2)*S,(X-k-2)*S,(Y-2)*S),fill=lo,width=S)
  if Y-y>100:
   for xx,yy in [(x+7,y+7),(X-7,y+7),(x+7,Y-7),(X-7,Y-7)]:
    d.polygon([(xx*S,(yy-3)*S),((xx+3)*S,yy*S),(xx*S,(yy+3)*S),((xx-3)*S,yy*S)],fill='#C5A079')
def text(im,x,y,t,size=14,color=None,weight=False,center=False,ser=False):
 d=ImageDraw.Draw(im); f=ImageFont.truetype(serif if ser else bold if weight else reg,size*S);d.text((x*S,y*S),t,font=f,fill=color or C['ink'],anchor='mt' if center else 'lt')
def lines(im,x,y,ls,size=14,step=22,color=None):
 for i,t in enumerate(ls):text(im,x,y+i*step,t,size,color)
def pic(im,a,x,y,w,h=None,nearest=True):
 h=h or w; a=a.resize((round(w*S),round(h*S)),Image.Resampling.NEAREST if nearest else Image.Resampling.LANCZOS);im.paste(a,(round(x*S),round(y*S)),a if a.mode=='RGBA' else None)
def thumb(im,k,cx,cy,maxw,maxh):
 a=sprites[k];scale=min(maxw/a.width,maxh/a.height);w,h=a.width*scale,a.height*scale;pic(im,a,cx-w/2,cy-h/2,w,h)
def button(im,x,y,w,h,t,primary=True):
 box(im,(x,y+3,x+w,y+h),'#A17B58' if not primary else '#303D30',r=6)
 box(im,(x,y,x+w,y+h-3),C['green'] if primary else C['paper'],'#303D30' if primary else '#A17B58',8,2)
 text(im,x+w/2,y+(h-16)/2-1,t,15,C['cream'] if primary else C['ink'],True,True)
 if primary:
  d=ImageDraw.Draw(im);cx=x+14;cy=y+h//2-1;d.polygon([(cx*S,(cy-4)*S),((cx+5)*S,cy*S),(cx*S,(cy+4)*S)],fill='#D9E18A')
def base(title,sub):
 im=Image.new('RGB',(W*S,H*S),C['bg']);box(im,(0,0,360,76),C['ink']);
 box(im,(0,0,360,3),'#75447B');box(im,(0,69,360,71),'#A17B58');box(im,(0,72,360,75),'#FFC969');
 text(im,16,12,title,23,C['cream'],True,ser=True);text(im,17,44,sub,12,'#F1D1A5');
 d=ImageDraw.Draw(im)
 for x,y in [(338,48),(348,48),(343,42),(343,54)]:
  d.polygon([(x*S,(y-2)*S),((x+2)*S,y*S),(x*S,(y+2)*S),((x-2)*S,y*S)],fill='#E6BD91')
 return im
def nav(im,active):
 box(im,(0,583,360,640),C['paper'],C['line']);box(im,(0,583,360,585),'#A17B58')
 for x,t in [(14,'Meu lar'),(187,'Vizinhança')]:
  button(im,x,589,159,44,t,t==active)
def room(keys):
 im=background.copy()
 for k in ['poster','shelf','sofa','plant','lamp','figurine']:
  if k not in keys:continue
  a=sprites[k];x,y=M['placements_anchor_xy'][k];ax,ay=M['sprites'][k]['anchor'];im.alpha_composite(a,(x-ax,y-ay))
 return im
# 01 home
im=base('Meu lar','Vila do Ipê  •  5 de 6 objetos');pic(im,room(['sofa','shelf','plant','lamp','poster']),0,76,360,360);box(im,(0,436,360,583),C['paper']);text(im,14,446,'Inventário',16,weight=True);text(im,344-100,450,'Arraste para mover',10,C['muted']);
for i,(k,t) in enumerate([('sofa','Sofá'),('plant','Planta'),('lamp','Luminária'),('poster','Cartaz')]):
 x=12+i*86;box(im,(x,474,x+77,561),C['bg'],C['line'],7);thumb(im,k,x+38.5,505,62,49);text(im,x+38.5,535,t,10,weight=True,center=True);text(im,x+38.5,549,'Na casa',9,C['muted'],center=True)
text(im,180,568,'‹   1 de 2   ›',10,C['muted'],center=True);nav(im,'Meu lar');im.save(OUT/'01_home.png')
# 02 menu
im=base('Vizinhança','Escolha um pequeno encontro');text(im,16,95,'Hoje em Vila do Ipê',19,weight=True,ser=True)
for y,n,sub,desc,k in [(132,'Davi','O cartaz do espetáculo','Quebra-cabeça  •  6 peças','poster'),(332,'Dona Nataliana','A criatura da lagoa','Busca de objetos  •  3 alvos','figurine')]:
 box(im,(14,y,346,y+183),C['paper'],C['line'],10);pic(im,portraits[n],24,y+12,92,92,False);text(im,128,y+16,n,15,weight=True);text(im,128,y+43,sub,12);text(im,128,y+65,desc,10,C['muted']);text(im,25,y+112,'Lembrança',10,C['muted']);thumb(im,k,71,y+151,35,38);button(im,128,y+123,204,45,'Visitar')
nav(im,'Vizinhança');im.save(OUT/'02_neighborhood.png')
# 03 dialogue
im=base('O cartaz do espetáculo','Encontro com Davi');pic(im,room(['sofa','shelf','plant','lamp']),0,76,360,360);box(im,(14,286,346,575),C['paper'],C['line'],12,2);pic(im,portraits['Davi'],26,298,112,106,False);text(im,153,312,'Davi',22,weight=True,ser=True);text(im,153,344,'O pequeno diretor',12,C['muted']);lines(im,28,419,['“A peça já está praticamente pronta!','Só falta o cartaz, o cenário e os','figurinos. Vamos começar pelo cartaz?”'],13,20);button(im,26,498,308,49,'Ajudar Davi');button(im,14,585,332,44,'Voltar à vizinhança',False);im.save(OUT/'03_dialogue.png')
# 04 puzzle: actual art inside poster, crop frame, use target preview and loose pieces
im=base('O cartaz do espetáculo','Arraste cada peça ao lugar certo');text(im,16,91,'Peças encaixadas',14,weight=True);text(im,320,91,'2 / 6',14,C['green'],True,center=True);box(im,(16,115,344,122),'#E6BD91',r=3);box(im,(16,115,125,122),C['green'],r=3)
art=sprites['poster'].crop((4,4,29,38));art=art.resize((150,204),Image.Resampling.NEAREST); pieces=[art.crop((c*50,r*102,(c+1)*50,(r+1)*102)) for r in range(2) for c in range(3)]
# render as 3x2 slots, 50x102 logical dimensions
ox,oy=105,146;box(im,(95,136,265,360),C['paper'],C['line'],9)
for i,p in enumerate(pieces):
 x=ox+(i%3)*50;y=oy+(i//3)*102;box(im,(x,y,x+49,y+101),'#E6BD91',C['line']);
 if i in [0,4]:pic(im,p,x,y,50,102)
 else:
  ghost=Image.new('RGBA',p.size,'#E6BD91');ghost=Image.blend(ghost,p,.16);pic(im,ghost,x,y,50,102)
text(im,16,379,'Peças restantes',15,weight=True)
for j,i in enumerate([5,2,1,3]):
 x=25+j*83;box(im,(x-6,403,x+57,523),C['paper'],C['line'],6);pic(im,pieces[i],x,412,50,102)
button(im,14,585,332,44,'Voltar',False);text(im,180,546,'Sem tempo limite. Vá no seu ritmo.',12,C['muted'],center=True);im.save(OUT/'04_puzzle.png')
# 05 hidden object: schematic scene, use already created sprites plus simple procedural props at native 180x180
im=base('A criatura da lagoa','Toque nos três objetos que faltam');text(im,16,92,'Objetos encontrados',14,weight=True);text(im,324,92,'1 / 3',14,C['green'],True,center=True)
scene=Image.new('RGBA',(180,180),'#E6BD91');d=ImageDraw.Draw(scene);d.rectangle((0,0,179,44),fill='#C5A079');d.rectangle((0,44,179,179),fill='#9C5D3E');
for y in [48,88,128,168]:d.line((0,y,179,y),fill='#85432E',width=1)
# tabletop props, labels external not embedded
# book
for x,y,c in [(12,63,'#75447B'),(22,67,'#C6413E'),(111,119,'#527638'),(144,64,'#3C6473')]:
 d.rectangle((x,y,x+26,y+16),fill='#FFF1C9',outline='#512A2B');d.rectangle((x,y-3,x+26,y+11),fill=c,outline='#512A2B');d.line((x+4,y+1,x+21,y+1),fill='#FFC969')
# magnifier
d.ellipse((112,63,132,83),fill='#B2D4CB',outline='#3C2530',width=3);d.line((128,79,140,91),fill='#512A2B',width=5);d.line((117,68,122,66),fill='#FFF8E5',width=2)
# lantern
d.rectangle((53,100,67,129),fill='#FFC969',outline='#512A2B',width=2);d.rectangle((50,97,70,102),fill='#65352D');d.rectangle((50,127,70,132),fill='#65352D');d.arc((55,90,65,103),180,360,fill='#512A2B',width=2);d.line((58,102,58,127),fill='#85432E');d.line((63,102,63,127),fill='#85432E')
# outline of the already-found green book
d.rectangle((108,114,140,140),outline='#D9E18A',width=2)
# props existing and papers
a=sprites['figurine'];scene.alpha_composite(a,(77,69));scene.alpha_composite(sprites['plant'],(145,11));scene.alpha_composite(sprites['poster'].resize((22,28),Image.Resampling.NEAREST),(72,11));
for x,y in [(16,137),(80,143),(145,142)]:d.rectangle((x,y,x+20,y+15),fill='#F9E1BA',outline='#785D4A');d.line((x+3,y+5,x+17,y+5),fill='#C5A079');d.line((x+3,y+9,x+14,y+9),fill='#C5A079')
pic(im,scene,0,128,360,360);box(im,(0,489,360,583),C['paper']);
for i,(lab,st) in enumerate([('Lanterna','A buscar'),('Livro verde','Encontrado'),('Lupa','A buscar')]):
 x=12+i*116;box(im,(x,499,x+108,561),C['greenlight'] if i==1 else C['bg'],C['line'],7);text(im,x+54,512,lab,13,weight=True,center=True);text(im,x+54,536,st,10,C['muted'],center=True)
button(im,14,585,332,44,'Voltar',False);im.save(OUT/'05_hidden_objects.png')
# 06 reward
im=base('Uma nova lembrança','Atividade concluída');box(im,(14,100,346,565),C['paper'],C['line'],12,2);text(im,180,124,'Parabéns!',25,weight=True,center=True,ser=True);text(im,180,159,'Você recebeu um novo objeto.',13,C['muted'],center=True);box(im,(90,195,270,357),C['bg'],C['line'],10);thumb(im,'poster',180,276,100,126);
for x,y in [(105,215),(255,215),(105,337),(255,337)]:
 d=ImageDraw.Draw(im);d.polygon([(x*S,(y-5)*S),((x+2)*S,(y-2)*S),((x+5)*S,y*S),((x+2)*S,(y+2)*S),(x*S,(y+5)*S),((x-2)*S,(y+2)*S),((x-5)*S,y*S),((x-2)*S,(y-2)*S)],fill='#FFC969')
text(im,180,379,'O cartaz do espetáculo',19,weight=True,center=True,ser=True);text(im,180,410,'Lembrança de Davi  •  Parede',12,C['muted'],center=True);lines(im,38,439,['“Pode ficar com ele! Na verdade,','já tive uma ideia melhor para a peça.”'],13,22);button(im,28,501,304,46,'Decorar meu lar');button(im,14,585,332,44,'Vizinhança',False);im.save(OUT/'06_reward.png')
# 3x2 overview at full logical size, section labels outside app screens
files=sorted(OUT.glob('0*.png')); labels=['01  Decoração e inventário','02  Menu de atividades','03  Diálogo','04  Quebra-cabeça','05  Busca de objetos','06  Recompensa']; CW,CH=360,640; sheet=Image.new('RGB',(3*CW+4*24,2*(CH+36)+3*24),'#291B25');draw=ImageDraw.Draw(sheet)
f=ImageFont.truetype(bold,15)
for i,p in enumerate(files):
 x=24+(i%3)*(CW+24);y=24+(i//3)*(CH+60);draw.text((x,y),labels[i],font=f,fill='#FFF1C9');sheet.paste(Image.open(p).resize((CW,CH),Image.Resampling.LANCZOS),(x,y+26))
sheet.save(OUT/'overview.png')
