"""Package the cropped RGBA assets in an editable, layered RGB PSD."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import json,struct,math
root=Path('Sources/ChristmasPlaygroundApp/Resources/Layers')
layout=json.loads((root/'layout.json').read_text())
art=Image.open(root/'park.jpg').convert('RGB')
layers=[('Park',0,0,art.copy())]
def put(name,dx=0,dy=0,opacity=1,at=None):
 x,y,w,h=layout[name]
 sprite=Image.open(root/(name+'.png')).convert('RGBA')
 if opacity<1:sprite.putalpha(sprite.getchannel('A').point(lambda a:a*opacity))
 if at:x,y=at[0]/.3-w/2,at[1]/.3-h/2
 x,y=round(x+dx/.3),round(y+dy/.3)
 layers.append((name,x,y,sprite))
 art.paste(sprite,(x,y),sprite)
put('wheel',-34,6,.45)
for n,i in enumerate([0,1,2,3,4,5,6,8,9,7,8,9,10,3]):
 t=n*math.tau/14-1.93
 put('car%02d'%i,at=(272+210*math.cos(t),330+252*math.sin(t)))
put('wheel')
put('support',-18,-5)
put('hub',-18,-5)
for name in ('cabin','tea-deck','cup0','cup3','tea-post','cup1','cup2','gingerbread','ice','penguin0','penguin1','penguin2','sleigh','leg1','leg3','leg0','leg2','horse','floor','drum'):put(name)
for x in [822,850,906,1078,1121]:put('pole',x-1084,-3)
for name in ('pony-red','pony-blue','pony-brown','canopy','foreground'):put(name)
art.resize((1517,1018),Image.Resampling.LANCZOS).save('Assets/Assembly.jpg',quality=95)
def pack(fmt,*v):return struct.pack('>'+fmt,*v)
def size(b):return pack('I',len(b))+b
def writePSD():
 records=[];pixels=[]
 for name,x,y,im in layers:
  w,h=im.size
  ids=[0,1,2] if im.mode=='RGB' else [0,1,2,-1]
  info=pack('iiiiH',y,x,y+h,x+w,len(ids))
  for i in ids:
   channel=b'\0\0'+im.getchannel(i if i>=0 else 3).tobytes()
   pixels.append(channel)
   info+=pack('hI',i,len(channel))
  title=bytes([len(name)])+name.encode()
  title+=bytes(-len(title)%4)
  records.append(info+b'8BIMnorm'+bytes([255,0,0,0])+size(bytes(8)+title))
 data=pack('h',len(records))+b''.join(records)+b''.join(pixels)
 data+=bytes(len(data)%2)
 with open('Assets/ChristmasMarket.psd','wb') as file:
  file.write(b'8BPS'+pack('H6xHIIHH',1,3,art.height,art.width,8,3)+bytes(8))
  file.write(size(size(data)+bytes(4)))
  file.write(bytes(2))
  for ch in art.split():file.write(ch.tobytes())
writePSD()
with Image.open('Assets/ChristmasMarket.psd') as ps:
 assert ps.size==art.size and len(ps.layers)==len(layers)
 print(len(ps.layers),'layers')
 ps.load()
 assert ps.tobytes()==art.tobytes()
# Contact sheet for checking transparency without any of the scenery.
proof=Image.new('RGB',(1520,1040),'#252038')
d=ImageDraw.Draw(proof)
def sprite(name,x,y,w,h):
 a=Image.open(root/(name+'.png'))
 assert a.mode=='RGBA' and a.getchannel('A').getextrema()==(0,255)
 a.thumbnail((w,h),Image.Resampling.LANCZOS)
 proof.paste(a,(x+(w-a.width)//2,y+(h-a.height)//2),a)
sprite('wheel',36,12,330,378)
sprite('support',435,105,215,270)
sprite('hub',501,15,85,85)
for n in range(11):sprite('car%02d'%n,20+n%6*118,392+n//6*115,96,106)
sprite('canopy',808,10,592,338)
sprite('floor',820,523,577,120)
sprite('drum',1030,351,163,164)
sprite('pole',780,363,25,130)
for n,color in enumerate(('red','blue','brown')):
 sprite('pony-'+color,[824,1203,1365][n],357,[183,142,129][n],152)
sprite('gingerbread',22,650,350,170)
sprite('tea-post',400,658,125,140)
sprite('tea-deck',24,920,488,100)
for n in range(4):sprite('cup'+str(n),10+n*130,822,130,96)
sprite('ice',569,923,246,92)
for n in range(3):sprite('penguin'+str(n),546+97*n,803,97,109)
sprite('cabin',607,626,182,167)
sprite('sleigh',854,670,307,320)
sprite('horse',1186,657,316,191)
for n in range(4):sprite('leg'+str(n),1196+n*74,858,72,141)
proof.save('Assets/Layers.jpg',quality=96)
