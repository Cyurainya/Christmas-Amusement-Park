"""Paint the shop assets and isolate train cars at source resolution."""
import numpy as np, cv2 as cv
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageColor
from pathlib import Path
from math import *
import random,json
root=Path("Sources/ChristmasPlaygroundApp/Resources/Layers")
fontdir='/System/Library/Fonts/Supplemental/'
titles=['Snowflake Bakes','Warm Sip Hut']
labels=[['肉桂卷','糖霜曲奇','红绿糖粒甜甜圈','苹果派','黄油圣诞小饼干','水果挞'],['经典热可可','香草热牛奶','香料热苹果酒','薄荷热巧克力','肉桂香梨茶','无酒精黄油热饮']]
def lettering(text,font,size,color,index=0):
 f=ImageFont.truetype(fontdir+font,size,index=index)
 a,b,c,d=f.getbbox(text)
 im=Image.new('RGBA',(c-a+6,d-b+6))
 ImageDraw.Draw(im).text((3-a,3-b),text,font=f,fill=color)
 return im
def prepare(src,base,save,empty,poly,px,grow,blur,blend,meta):
 # Geometry is in 0.3 x source pixels. The two stalls remain in place, so
 # their cutouts can grow over the existing illustration without a gap.
 painted=src.copy()
 for i,(name,x,y,w,h,ang,path) in enumerate([
  ('bakery',698,711,123,24,-3,[570,747,589,740,599,714,620,718,629,716,630,699,639,687,752,692,769,701,768,721,802,726,822,717,865,713,871,737,866,752,866,915,854,925,837,939,816,944,790,952,766,953,669,937,659,941,648,933,637,941,618,931,610,912,594,909,593,796,598,751]),
  ('hut',1262,704,163,29,1,[1104,705,1111,691,1163,691,1172,676,1354,674,1364,704,1393,746,1371,752,1360,800,1341,794,1322,823,1265,846,1265,921,1160,931,1109,903])]):
  sign=Image.new('RGB',(px(w),px(h)),'#ffe8da')
  arr=np.array(sign).astype('float32')
  Y,X=np.mgrid[:arr.shape[0],:arr.shape[1]]
  arr+= (6*np.sin(Y/19)+np.random.default_rng(44).normal(0,2,X.shape))[:,:,None]
  sign=Image.fromarray(np.uint8(np.clip(arr,0,255)))
  text=lettering(titles[i],'Georgia Bold Italic.ttf',92,'#922f47' if not i else '#764036')
  text=text.resize((px(w-7),px(h-7)),Image.Resampling.LANCZOS)
  sign.paste(text,(px(3.5),px(3.5)),text)
  sign=sign.convert('RGBA')
  mask=Image.new('L',sign.size)
  ImageDraw.Draw(mask).rounded_rectangle((0,0,sign.width-1,sign.height-1),radius=15,fill=255)
  sign.putalpha(mask.filter(ImageFilter.GaussianBlur(2)))
  sign=sign.rotate(ang,expand=True,resample=Image.Resampling.BICUBIC)
  xx=px(x)-sign.width//2;yy=px(y)-sign.height//2
  sl=np.s_[yy:yy+sign.height,xx:xx+sign.width]
  data=np.array(sign)
  painted[sl]=blend(painted[sl],data[:,:,:3][:,:,::-1],data[:,:,3])
  m=empty();poly(m,*path)
  save(name,m,painted,2)
 # Restore just the skyline behind both train silhouettes.
 erase=empty()
 poly(erase,857,335,868,307,888,294,918,284,969,284,976,277,978,295,936,302,896,321,881,342)
 poly(erase,1093,355,1096,307,1119,270,1153,276,1178,248,1226,232,1274,225,1264,247,1265,270,1224,279,1189,299,1154,324,1113,362)
 for left,right,top,bottom in [(850,983,270,345),(1085,1277,215,365)]:
  b=np.s_[px(top):px(bottom),px(left):px(right)]
  a=erase[b]
  y,x=np.mgrid[:a.shape[0],:a.shape[1]]
  sy=px(top)-7-(px(bottom-top)-y)//3
  bg=src[sy,x+px(left)]
  # Feather patched skyline into the existing paint without erasing the rail.
  if left==1085:
   a=cv.morphologyEx(a,cv.MORPH_CLOSE,np.ones((11,11),np.uint8))
   cv.circle(a,(px(1174-left),px(258-top)),px(6),255,-1)
   bg=blend(bg,src[px(top)-160:px(top)-160+a.shape[0],px(left):px(right)],np.clip((x/3.333+left-1141)*1.2,0,42))
  base[b]=blend(base[b],blur(bg,1.8),blur(grow(a,4),4))
 # Original locomotive and passenger cars separated, level their wheelbases.
 for name,angle,path in [
 ('engine',-41,[1095,350,1094,334,1105,325,1100,310,1110,307,1114,318,1123,312,1119,297,1131,288,1147,285,1154,291,1159,320,1116,362,1098,357]),
 ('coach',-33,[1147,282,1155,282,1157,269,1162,267,1169,275,1178,268,1170,261,1171,257,1178,261,1185,259,1182,251,1189,248,1196,257,1201,257,1206,283,1165,313,1157,311]),
 ('tail',-15,[1202,255,1213,252,1213,242,1218,239,1227,248,1231,245,1228,237,1234,237,1236,242,1240,235,1245,235,1250,240,1253,230,1269,231,1259,241,1264,268,1209,282])]:
  m=empty();poly(m,*path);save(name,m)
  out=root/(name+'.png')
  cut=Image.open(out).convert('RGBA').rotate(angle,expand=True,resample=Image.Resampling.BICUBIC)
  cut=cut.crop(cut.getbbox());cut.save(out)
  meta[name][2:]=cut.size

# Small illustrated still lifes. Paint in layers of warm and cool glazes,
# then add a shared canvas grain and broken edges at export.
R=random.Random(310)
rng=np.random.default_rng(42)
S=3
def start(w,h):
 global im,d
 im=Image.new('RGBA',(w*S,h*S));d=ImageDraw.Draw(im)
def pts(seq):return [(round(x*S),round(y*S)) for x,y in seq]
def oval(x,y,w,h,c):d.ellipse(pts([(x-w,y-h),(x+w,y+h)]),fill=c)
def rect(x,y,r,b,rad,c):d.rounded_rectangle(pts([(x,y),(r,b)]),radius=round(rad*S),fill=c)
def poly(seq,c):d.polygon(pts(seq),fill=c)
def line(seq,w,c):d.line(pts(seq),fill=c,width=max(1,round(w*S)),joint='curve')
def fade(a,b,t):return tuple(round(u+(v-u)*t) for u,v in zip(ImageColor.getrgb(a),ImageColor.getrgb(b)))
def pearl(x,y,w,h,base,hi):
 for i in range(13):
  k=i/13
  oval(x-k*.23*w,y-k*.36*h,w*(1-k*.7),h*(1-k*.62),fade(base,hi,k))
def polar(x,y,r,n=5,k=.5,tilt=0):
 return [(x+cos(i*pi/n+tilt-pi/2)*r*(k if i%2 else 1),y+sin(i*pi/n+tilt-pi/2)*r*(k if i%2 else 1)) for i in range(n*2)]
def holly(x,y,k=1):
 for side in [-1,1]:
  for j in [0,1]:
   u=x+side*k*(12-j*6);v=y-(5+j*8)*k
   poly([(x,y),(u-side*4*k,v-4*k),(u+side*2*k,v-3*k),(u+side*9*k,v-6*k),(u+side*4*k,v+2*k),(u,v+2*k),(u-side*1*k,v+5*k)],['#22564a','#347968'][j])
   line([(x,y),(u+side*5*k,v-3*k)],.9*k,'#97ac66')
 for dx,dy in [(-4,-2),(4,0),(0,5)]:pearl(x+dx*k,y+dy*k,4*k,4*k,'#851730','#ff6554')
def finish(name,amount=1):
 a=np.array(im);h,w=a.shape[:2]
 yy,xx=np.mgrid[:h,:w].astype('float32')
 def noise(q,r):return cv.resize(rng.standard_normal((h//q+1,w//r+1),dtype=np.float32),(w,h),interpolation=cv.INTER_CUBIC)
 # Slight impasto and dry brush marks.
 a=cv.remap(a,xx+noise(6,4)*amount,yy+noise(4,8)*amount,cv.INTER_LINEAR)
 a=cv.GaussianBlur(a,(0,0),.55*amount)
 grit=noise(13,9)*3+noise(3,8)*3+noise(1,1)*4+2.6*np.cos(yy*2.7)+1.8*np.sin(xx*2.1)
 a[:,:,:3]=np.clip(a[:,:,:3]+grit[:,:,None]*amount,0,255)
 Image.fromarray(a).save(root/(name+'.png'))
def center(text,x,y,w,h):
 scale=min(w*S/text.width,h*S/text.height)
 a=text.resize((round(text.width*scale),round(text.height*scale)),Image.Resampling.LANCZOS)
 im.alpha_composite(a,(round(x*S-a.width/2),round(y*S-a.height/2)))
cream='#fff4d8';berry='#aa253f'
def plate():
 for y,w,h,c in [(124,88,15,'#744133'),(120,86,16,'#9b6161'),(117,87,17,'#ffe2a5'),(116,84,16,'#fffae9'),(115,79,14,'#dc9b70'),(115,77,13,'#fff0d4'),(114,66,12,'#dc9671')]:oval(110,y,w,h,c)
def pastry(i):
 start(220,150);plate()
 if i==0:
  for j in range(37):
   oval(110,88-j,64+j*.19,36,fade('#8b3424','#ed9c42',j/36))
  for j in range(140):
   x=R.uniform(48,170); y=88+(1-((x-110)/64)**2)**.5*30
   line([(x,y-30),(x+R.uniform(-2,3),y-R.random()*8)],1,R.choice(['#d47631','#ea9841','#b45326']))
  oval(110,55,67,37,'#913620')
  t=np.arange(0,5.6*pi,.025)
  sw=[(110+(3.5*j+1)*cos(j),54+(1.84*j+1)*sin(j)) for j in t]
  for h,w,c in [(0,14,'#bf5529'),(-4,12,'#ef973a'),(-6,7,'#ffc660'),(-8,2,'#ffef9f')]:line([(x,y+h) for x,y in sw],w,c)
  for j in range(5):
   x=57+j*24;y=51+32*sqrt(1-((x-110)/67)**2)
   line([(x-7+sin(t*.19)*4+t*.16,t) for t in range(int(97-y),int(y+12+10*sin(j)))],4,cream)
  for j in range(43):oval(R.uniform(68,150),R.uniform(31,68),1.2,1.3,cream)
 elif i in [1,4]:
  for j,(x,y,r) in enumerate([(78,77,39),(143,78,38),(112,54,49)]):
   if i==1:
    for off,k,c in [(6,1,'#963d1b'),(2,1,'#ed923f'),(0,.95,'#ffcd72'),(0,.86,['#cc4e54','#48816c','#fff6df'][j])]:
     poly(polar(x,y+off,r*k,6,.66,.23*j),c)
    for a in range(6):
     t=a*pi/3+.23*j-pi/2
     for l in [0,.82,-.82]:
      p=x+cos(t)*r*.4,y+sin(t)*r*.4
      q=x+cos(t)*r*.67,y+sin(t)*r*.67
      line([(x,y),p,q if not l else (p[0]+cos(t+l)*r*.24,p[1]+sin(t+l)*r*.24)],2.3,cream if j<2 else '#bd4250')
    pearl(x,y,5,5,berry,'#f57863')
   else:
    for off,c in [(6,'#ac5229'),(0,'#efac51')]:poly(polar(x,y+off,r*.86,16,.91),c)
    oval(x,y,r*.54,r*.52,'#b76028')
    for k in range(17):
     t=k*tau/17
     pearl(x+r*.60*cos(t),y+r*.6*sin(t),r*.235,r*.23,'#d57c32','#ffe493')
    pearl(x,y,r*.29,r*.29,'#90132b','#fe5441')
    oval(x-4,y-5,3,2,'#ffdfb6')
 elif i==2:
  pearl(110,81,73,43,'#a04021','#ffbd5b')
  oval(110,65,75,38,'#db8733')
  for x in range(42,180,8):
   y=66+32*sqrt(1-((x-110)/74)**2)
   oval(x,y-5,6,9+4*sin(x),'#ef93a6')
  pearl(110,62,74,40,'#e47792','#ffd7d8')
  oval(110,58,25,14,'#9a392c');oval(110,63,20,10,'#da842c')
  for _ in range(125):
   t=R.random()*tau;r=R.uniform(.41,.94);x=110+73*r*cos(t);y=61+38*r*sin(t);a=R.random()*pi
   line([(x,y),(x+5*cos(a),y+4*sin(a))],2.7,R.choice([berry,'#2c8463',cream,'#f84139']))
 else:
  for j in range(26):
   oval(110,93-j,63+j*.46,30,fade('#9c4220','#ffb54d',j/26))
  for j in range(29):
   t=j*pi/28
   line([(110+72*cos(t),69+31*sin(t)),(110+62*cos(t),91+31*sin(t))],2,'#b6612a')
  oval(110,68,72,33,'#963524')
  if i==3:
   for j in range(24):
    t=j*tau/24
    pearl(110+45*cos(t),62+19*sin(t),19,11,'#aa4125','#ffbd57')
   for direction in [-1,1]:
    for j in range(-4,5):
     q=[(x,63+direction*(x-110)*.51+j*17) for x in range(39,183) if ((x-110)/72)**2+((direction*(x-110)*.51+j*17)/33)**2<1]
     if q:line(q,10,'#ed9836');line(q,4,'#ffce77')
   for j in range(32):
    t=j*tau/32
    pearl(110+69*cos(t),65+31*sin(t),9,7,'#c46826','#ffd472')
   holly(115,46)
  else:
   oval(110,63,68,33,cream)
   for j in range(18):
    t=j*2.4; r=54*sqrt(j/18)
    x=110+r*cos(t);y=60+r*.53*sin(t)
    a,b=[('#891937','#ff6250'),('#31203e','#7472ac'),('#de7320','#ffd338')][j%3]
    pearl(x,y,15,14,a,b);oval(x-5,y-6,3,1.8,cream)
   holly(107,33)
 finish('bake'+str(i),1.25)
def drink(i):
 start(220,150);plate()
 base,hi,tea=[('#822239','#ef5353','#673321'),('#bc8272','#fff6e3','#fff6db'),('#a54017','#ffa634','#b54115'),('#145052','#50ab9a','#5a2920'),('#487555','#cee091','#bf6522'),('#bd5920','#ffbe3c','#f5b753')][i]
 for w,c in [(16,base),(10,hi),(3,cream)]:
  line([(147+37*cos(t),75+26*sin(t)) for t in np.arange(-1.6,1.68,.04)],w,c)
 for j in range(47):
  k=j/47
  rect(50+53*k,36,156-30*k,120-6*k,30-19*k,fade(base,hi,k))
 oval(103,46,54,20,'#b96036');oval(103,42,55,20,cream);oval(103,43,51,17,base);oval(103,47,49,13,tea)
 for j in range(22):
  t=R.random()*tau;oval(104+44*cos(t),47+9*sin(t),1.3,1.1,'#ffe39f')
 if i in [0,1,3,5]:
  for j in range(12):
   t=j/12; x=101+sin(t*12)*7
   pearl(x,43-28*t,35-27*t,9,'#dab18c','#fffbe1')
  for j in range(21):
   x=R.uniform(82,121);y=R.uniform(24,44)
   oval(x,y,1.5,1.3,berry if i==3 else '#ad6c32')
 if i==3:
  path=[(129,45),(146,12),(153,9),(160,11),(162,19)]
  line(path,9,cream)
  for x,y in [(133,38),(138,29),(143,19),(149,11),(158,11)]:line([(x-3,y-2),(x+3,y+1)],4,berry)
 elif i in [2,4,0]:
  line([(84,46),(66,10)],9,'#8e401f');line([(82,44),(64,12)],3,'#da8851')
  oval(66,10,5,3,'#67231c')
  if i==2:
   oval(129,33,23,23,berry);oval(129,33,20,20,'#ffebac');oval(129,33,17,17,'#ff9337')
   for n in range(8):line([(129,33),(129+17*cos(n*pi/4),33+17*sin(n*pi/4))],1.6,'#ffebac')
  if i==4:
   pearl(128,38,19,17,'#91a438','#ffed99');pearl(125,27,12,16,'#b9c84e','#fff4ac')
   line([(124,18),(120,8)],3,'#80402a')
   poly([(122,15),(129,7),(143,8),(131,15)],'#488147')
 elif i==1:poly(polar(83,27,17,5,.53,.2),'#e29337')
 else:
  for x,y in [(87,33),(116,27)]:rect(x-9,y-9,x+9,y+8,4,'#ffde70')
 if i in (0,3):
  for a in range(6):
   t=a*pi/3
   line([(103,88),(103+18*cos(t),88+18*sin(t))],2.6,cream)
   for b in [-.8,.8]:
    p=103+9*cos(t),88+9*sin(t)
    line([p,(p[0]+6*cos(t+b),p[1]+6*sin(t+b))],2,cream)
 else:holly(103,91,1.4)
 for x in (68,78,128,138):oval(x,85,1.7,1.7,cream)
 finish('drink'+str(i),1.2)
def plank(x,y,w,h):
 rect(x-2,y-2,x+w+2,y+h+4,6,'#56222a')
 rect(x,y,x+w,y+h,5,'#8e432d')
 for j in range(1,int(h)):
  c=fade('#873b2a','#de8750',min(1,.94-j/h*.79+.09*sin(j)))
  line([(x+3,y+j),(x+w-3,y+j)],1.2,c)
 for _ in range(round(w*.17)):
  u=R.uniform(x+5,x+w-8);v=R.uniform(y+3,y+h-4)
  line([(j,v+sin(j*.046+v)*1.6) for j in range(int(u),int(min(u+R.uniform(12,150),x+w-4)),4)],.6,R.choice(['#a65339','#c57146','#954735']))
 line([(x+5,y+2),(x+w-5,y+2)],1.6,'#f9b772')
def garland(x,y,w,curve):
 for j in range(w):
  v=y+sin(j*pi/w)*curve
  for k in [-1,1]:
   line([(x+j,v),(x+j+R.uniform(-11,11),v+R.uniform(4,17)*k)],R.uniform(1,3),R.choice(['#123f37','#28604d','#256055','#4a7a5a','#7f995b']))
 for j in range(14,w,38):
  v=y+sin(j*pi/w)*curve
  pearl(x+j,v,6,6,'#b97428','#fff29c');oval(x+j,v,3,3,'#fffada')
  if j%3==0:pearl(x+j-10,v+3,6,7,'#8b2033','#ff6965')
def shelf(i):
 start(800,644)
 dark,mid=['#742535','#a42f3c'] if not i else ['#123e3c','#266054']
 rect(33,81,767,605,21,'#663336')
 for j in range(12):
  x=52+58*j
  rect(x,105,x+57,585,1,fade('#673032','#944838',R.random()))
  for k in range(10):
   u=x+R.uniform(4,53)
   line([(u+sin(y/33+u)*2,y) for y in range(145,586,10)],.7,'#8e4a36')
 for y in [160,378]:
  for x in [166,400,634]:
   for k in range(48):
    v=1-k/48
    oval(x,y+94,115*v,82*v,fade('#79382f','#c77c46',1-v))
   for j in range(11):
    u=x+R.uniform(-104,104);v=R.uniform(y+32,y+139)
    poly(polar(u,v,R.uniform(1.3,4),4,.26),'#e9b674')
 for x in [26,737]:
  rect(x,104,x+37,589,9,'#55262a');rect(x+3,109,x+33,586,7,'#b55b38')
  line([(x+10,126),(x+10,582)],4,'#e79355')
  for y in range(154,583,42):pearl(x+19,y,6,6,'#be722a','#fff6a2');oval(x+19,y,3,3,cream)
 plank(13,100,774,49)
 for row in [0,1]:
  y=298+row*218
  plank(17,y+14,766,54)
  plank(10,y,780,17)
  for col,x in enumerate([166,400,634]):
   for off,c in [(4,'#70342a'),(0,'#deb170'),(-2,'#fff0cc')]:rect(x-94,y+22+off,x+94,y+61+off,9,c)
   for side in [-1,1]:pearl(x+side*84,y+39,3,3,'#944933','#ffa557')
   txt=lettering(labels[i][row*3+col],'Songti.ttc',76,'#692b2a',1)
   center(txt,x,y+39,153,23)
 for x in [38,411]:garland(x,109,350,48)
 for k in range(30):
  x=17+k*26;y=91+4*sin(k)
  oval(x+10,y+9,21,13,'#e7cbd4');oval(x+11,y+4,22,13,'#fff7ef')
 for off,c in [(7,'#52272b'),(2,'#f4b670'),(0,dark)]:
  rect(147,42+off,653,138+off,34,c);oval(400,85+off,202,70,c)
 rect(161,54,639,126,24,mid);oval(400,83,188,60,mid)
 for x in [158,642]:holly(x,113,1.8)
 center(lettering(titles[i],'Georgia Bold Italic.ttf',168,'#fff1c8'),400,90,392,59)
 poly(polar(400,40,12,5,.48),'#ffdf87')
 for x in [366,434]:poly(polar(x,42,6,4,.34),'#ffdf87')
 for x in (750,):
  pearl(x,82,27,27,'#633237','#c26243');oval(x,82,21,21,dark)
  for k in [-1,1]:line([(x-8,82-8*k),(x+8,82+8*k)],3.3,cream)
 plank(26,591,748,18)
 for x in [24,607]:garland(x,600,167,-5);holly(x+84,605)
 finish('shelf'+str(i),.85)
def accessories():
 start(110,120)
 line([(55+24*cos(t),48+36*sin(t)) for t in np.arange(pi,tau+.1,.05)],6,'#f4b853')
 poly([(13,35),(98,35),(90,110),(21,110)],'#99213b')
 rect(12,34,98,46,3,'#dd4748')
 rect(49,34,61,110,1,'#edb75c')
 holly(56,58,1.4)
 poly(polar(55,85,11,5,.42),cream)
 finish('gift')
 start(78,75)
 for k in range(3):
  line([(15+k*24+5*sin(j/9+k),j) for j in range(8+k*5,73)],4,'#fff9e0')
 im.filter(ImageFilter.GaussianBlur(6)).save(root/'steam.png')
 start(36,36);poly(polar(18,18,17,4,.24),'#ffeb9c');finish('spark')
if __name__=='__main__':
 for i in range(6):pastry(i);drink(i)
 for i in range(2):shelf(i)
 accessories()
 for i in range(2):
  a=Image.open(root/f'shelf{i}.png')
  for j in range(6):
   t=Image.open(root/(('drink' if i else 'bake')+str(j)+'.png'))
   a.alpha_composite(t,((56+234*(j%3))*S,(162+218*(j//3))*S))
  a.resize((800,644),Image.Resampling.LANCZOS).save('/tmp/menu%d.png'%i)
