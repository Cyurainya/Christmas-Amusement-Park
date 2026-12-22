"""Rebuild transparent sprites from the supplied JPEG. Run from repository root."""
from pathlib import Path
import cv2 as cv
import numpy as np
from PIL import Image
import json
cv.setNumThreads(4)
S=10/3
root=Path('Sources/ChristmasPlaygroundApp/Resources/Layers')
root.mkdir(exist_ok=True,parents=True)
src=cv.imread('Assets/ChristmasMarket.jpg')
H,W=src.shape[:2]
meta={}
def px(v): return int(round(v*S))
def points(v):return np.rint(np.array(v).reshape(-1,2)*S).astype('int32')
def empty():return np.zeros((H,W),np.uint8)
def poly(a,*v,c=255):cv.fillPoly(a,[points(v)],c,cv.LINE_AA)
def line(a,w,*v,c=255):cv.polylines(a,[points(v)],False,c,px(w),cv.LINE_AA)
def oval(a,x,y,w,h,c=255):cv.ellipse(a,(px(x),px(y)),(px(w),px(h)),0,0,360,c,-1,cv.LINE_AA)
def blur(a,r): return cv.GaussianBlur(a,(0,0),r)
def grow(a,r): return cv.dilate(a,cv.getStructuringElement(cv.MORPH_ELLIPSE,(2*r+1,2*r+1)))
def save(name,m,img=src,soft=1):
 x,y,w,h=cv.boundingRect(m)
 x=max(0,x-6);y=max(0,y-6)
 b=np.s_[y:y+h+12,x:x+w+12]
 alpha=blur(m[b],soft)
 data=np.dstack((img[b],alpha))
 data[alpha==0,:3]=0
 cv.imwrite(str(root/(name+'.png')),data)
 meta[name]=[x,y,data.shape[1],data.shape[0]]
def patch(img,mask,r=3):
 x,y,w,h=cv.boundingRect(mask)
 b=np.s_[max(0,y-24):y+h+24,max(0,x-24):x+w+24]
 dst=img.copy()
 dst[b]=cv.inpaint(img[b],mask[b],r,cv.INPAINT_NS)
 return dst
def cut(name,*p,soft=1.2):
 a=empty();poly(a,*p);save(name,a,soft=soft);return a

# Trace the lit metalwork. Map its off-centre perspective drawing to a
# concentric ellipse so the axle and the support stay fixed as it turns.
spokes=empty()
for x,y in [(73,305),(96,188),(144,108),(219,54),(315,43),(394,80),(451,140),(487,215),(503,315),(481,422),(426,502),(309,561),(160,507),(105,420)]:
 line(spokes,6.6,307,306,x,y)
line(spokes,1.4,140,306,150,233,193,166,243,138,307,131,363,157,399,194,427,247,438,315,419,389,380,435,348,450,307,460,264,455,223,435,181,395,155,378,140,306)
for flag in [
(149,234,167,251,147,254),(146,254,161,271,144,274),(144,276,160,287,141,295),
(166,201,180,215,164,211),(180,190,193,199,177,200),(199,167,216,160,217,178),
(221,152,236,142,236,166),(262,141,277,140,271,157),(282,138,297,135,291,154),
(324,149,340,155,326,167),(342,157,359,161,342,177),(362,186,368,169,376,181),
(375,201,378,183,392,195),(393,221,410,222,402,207),(405,237,411,222,417,235),
(416,265,425,252,425,265),(415,281,429,265,431,281),(418,298,432,283,434,305),
(421,326,436,320,432,339),(417,343,431,339,428,355),(412,362,428,358,422,374),
(402,387,419,385,414,396),(394,396,410,397,401,409),(386,414,400,415,392,429),
(339,454,350,448,348,465),(324,458,335,455,335,471),(310,459,319,458,314,473),
(265,457,279,461,270,477),(242,444,232,464,232,440),(226,456,220,436,234,442),
(190,423,201,416,208,429),(177,408,192,403,187,422),(164,392,179,386,175,405),
(148,359,165,362,155,379),(144,338,159,344,148,356),(140,314,156,322,144,335)]:
 poly(spokes,*flag)
rim=empty()
Y,X=np.mgrid[:px(580),:px(530)].astype('float32')/S
u=(X-289)/214;v=(Y-301)/260
r=np.hypot(u,v); theta=np.arctan2(v,u)
# Trace the silhouette of the painted outer rail.
rail=[(73,306),(77,252),(95,188),(113,153),(144,108),(182,75),(221,54),(252,44),(283,41),(315,43),(355,55),(394,79),(425,105),(452,139),(474,176),(488,216),(499,265),(503,315),(498,365),(481,422),(457,466),(426,502),(391,530),(350,550),(309,562),(235,555),(164,507),(131,468),(105,420),(87,375),(77,339)]
rx,ry=np.array(rail).T
ra=np.arctan2((ry-301)/260,(rx-289)/214)
rr=np.hypot((rx-289)/214,(ry-301)/260)
def radius(t):return np.interp(t,ra,rr,period=np.pi*2).astype('float32')
s=np.s_[:r.shape[0],:r.shape[1]]
rim[s][abs(r-radius(theta))<.017]=255
# Fill the sector obscured by the gingerbread canopy using the top sector.
t=theta.copy()
hidden=(theta>1.55)&(theta<2.32)
t[hidden]=(theta[hidden]-1.55)*1.01-1.69
k=radius(t)
xs=(289+214*r*k*np.cos(t)+18*(1-r))*S
ys=(301+260*r*k*np.sin(t)+5*(1-r))*S
def project(img):return cv.remap(img,xs,ys,cv.INTER_CUBIC)
metal=src.copy();metal[s]=project(src)
disc=empty();disc[s]=project(spokes|rim)
disc[s][r>1.018]=0
disc[s][r<.088]=0
save('wheel',disc,metal,.95)
hub=empty();oval(hub,307,306,28,31)
save('hub',hub)
frame=empty()
poly(frame,291,313,306,320,209,583,185,583)
poly(frame,311,319,327,312,423,577,400,581)
# Replace crossing spokes on the front struts with uninterrupted metal from the same beams.
beams=src.copy()
for x1,y1,x2,y2,offset in [(300,316,196,582,0),(318,316,412,580,1)]:
 for y in range(px(y1),px(y2)):
  f=(y/S-y1)/(y2-y1)
  x=px(x1+(x2-x1)*f)
  w=px(9+3*f)
  sy=px(375+f*72) if offset else px(355+f*83)
  sx=px(x1+(x2-x1)*(sy/S-y1)/(y2-y1))
  beams[y,x-w:x+w]=src[sy,sx-w:sx+w]
save('support',frame,beams)
# Baskets, hangers and snow-covered roofs. Repair foreground beams on the
# cabins before using them at independent attachment points.
cars=empty()
def basket(i,x,y,w,p,repair=()):
 a=empty();oval(a,x,y,w,6)
 line(a,2.1,x,y+2,x,p[1]+3)
 poly(a,*p)
 if repair:
  b=empty();line(b,9,*repair)
  # Reuse the paint on the unobstructed half, then inpaint any remaining gap.
  im=src.copy()
  yy,xx=np.where((grow(b,6)>0)&(a>0))
  mirror=2*px(x)-xx
  valid=(b[yy,mirror]==0)&(a[yy,mirror]>0)
  im[yy[valid],xx[valid]]=src[yy[valid],mirror[valid]]
  gaps=empty()
  gaps[yy[~valid],xx[~valid]]=255
  im=patch(im,gaps,5)
 else:im=src
 save('car%02d'%i,a,im)
 cv.bitwise_or(cars,a,cars)
basket(0,205,68,29,(179,94,186,92,190,81,195,81,199,93,214,94,218,86,223,86,226,94,232,96,226,120,221,126,194,126,183,121),(221,67,234,101))
basket(1,298,56,28,(269,83,272,74,277,73,280,80,286,80,286,72,292,71,296,80,322,79,320,101,313,112,283,112,273,104),(315,50,312,114))
basket(2,383,88,26,(358,118,362,112,366,105,371,106,376,116,393,116,397,110,402,112,408,118,405,138,395,145,376,146,361,139),(393,80,368,148))
basket(3,439,146,23,(416,176,425,173,434,172,445,173,449,165,453,165,457,174,461,178,457,196,450,201,428,201,418,193),(451,139,416,179))
basket(4,470,222,24,(445,255,449,252,452,244,457,247,461,253,473,252,477,240,481,240,486,252,493,253,489,271,482,278,459,279,450,272),(488,216,497,251))
basket(5,478,318,23,(456,351,466,349,470,336,475,336,480,348,485,349,489,340,494,340,497,348,498,359,490,373,471,375,460,368),(453,314,502,315))
basket(6,462,421,23,(435,452,443,450,450,435,455,436,459,450,474,451,481,445,486,452,488,456,482,473,473,476,446,476,438,469),(482,419,452,479))
basket(7,81,426,29,(53,463,59,457,70,453,79,462,85,463,87,454,92,454,95,464,101,453,105,454,109,467,105,483,100,492,65,493,57,484),(94,417,110,454))
basket(8,48,306,25,(23,347,27,343,30,332,36,329,41,343,56,347,62,333,67,333,72,345,74,368,66,375,39,375,29,371))
basket(9,66,193,22,(44,229,50,224,57,211,62,211,66,225,86,224,94,218,101,223,100,245,92,253,56,258,47,249),(86,193,76,259))
basket(10,125,108,25,(97,143,103,133,109,125,114,128,119,140,140,141,147,131,152,136,155,147,149,164,139,171,116,171,102,163),(144,111,102,166))

# Middle carousel. Cut the horses separately from the fixed drum, floor
# and canopy. The foreground stands cover the corners of the turntable.
canopy=cut('canopy',972,327,980,336,976,346,985,366,999,381,997,396,1012,418,1033,437,1066,455,1109,472,1144,486,1154,486,1168,510,1162,537,1151,557,1103,568,1014,581,928,582,864,575,790,563,771,554,761,540,758,520,762,505,774,504,791,482,809,481,852,466,893,449,925,429,946,408,953,393,946,383,960,367,968,346,965,338,soft=2.7)
red=cut('pony-red',875,683,881,674,885,663,893,660,908,665,923,664,937,648,953,645,962,659,963,670,952,665,949,682,963,692,959,712,952,712,956,698,932,694,918,711,910,711,919,693,906,690,877,700,873,696,890,689,897,682,896,671,889,672,884,682,soft=2)
blue=cut('pony-blue',1053,685,1058,670,1067,665,1083,665,1090,647,1099,641,1106,657,1101,661,1094,655,1095,678,1108,689,1099,706,1093,704,1100,692,1086,690,1076,699,1076,708,1067,703,1061,693,1067,676,1063,675,1058,692,soft=2)
brown=cut('pony-brown',815,659,821,648,831,647,843,634,852,631,857,652,855,667,862,681,858,708,852,706,854,684,836,680,830,696,829,702,821,698,827,670,819,662,815,676,810,673,soft=2)
pole=cut('pole',1082,575,1087,575,1087,662,1082,662)
drum=empty();poly(drum,919,576,1024,575,1032,709,1012,713,929,712,914,708)
fixed=src.copy()
yy,xx=np.where((drum>0)&(np.arange(W)[None,:]<px(969)))
fixed[yy,xx]=src[yy,px(1942)-xx]
save('drum',drum,fixed)
floor=empty();poly(floor,798,698,858,688,1062,688,1126,700,1109,725,1109,754,1071,761,993,766,892,762,830,753)
holes=empty();poly(holes,799,697,857,685,1119,685,1117,711,1034,717,963,723,893,726,866,712)
poly(holes,1043,763,1048,745,1058,741,1074,758,1069,770)
# Continue the painted platform texture under the horses.
floorPaint=src.copy()
yy,xx=np.where((floor>0)&(np.arange(H)[:,None]<px(731)))
sy=np.round(px(725)+np.sin(xx/97+yy/41)*8).astype(int)
sx=np.round(px(975)+np.sin(xx/421)*280).astype(int)
floorPaint[yy,xx]=src[sy,sx]
yy,xx=np.where((floor>0)&(np.arange(W)[None,:]>0)&(np.arange(H)[:,None]>=px(731)))
floorPaint[yy,xx]=src[yy,np.clip(px(960)+(xx-px(960))//2,px(887),px(1040))]
floorPaint[yy,xx]=src[np.minimum(yy+(abs(xx/S-960)/75)**2*S,H-1).astype(int),np.clip(px(960)+(xx-px(960))//2,px(887),px(1040))]
save('floor',floor,floorPaint,1.7)
foreground=empty()
poly(foreground,764,702,833,707,862,715,872,725,869,745,864,751,864,775,770,775)
poly(foreground,1106,693,1120,690,1144,689,1145,766,1109,766,1112,724,1105,719)
poly(foreground,1040,783,1045,762,1048,759,1046,749,1051,743,1059,742,1068,757,1074,766,1076,786)
save('foreground',foreground)
# Tea ride and hand-painted cups
sugar=cut('gingerbread',54,544,65,539,84,546,102,537,114,539,135,528,153,517,170,501,173,490,167,475,172,467,181,469,191,464,199,471,195,488,198,501,217,517,243,530,267,541,283,549,302,540,306,550,297,578,290,582,217,585,145,586,68,584)
post=empty();poly(post,136,581,232,581,215,604,207,665,156,666,149,604)
deck=empty();poly(deck,52,683,56,669,75,655,123,647,250,647,291,657,304,669,290,678,286,698,249,706,203,709,140,708,83,701,62,694)
cups=empty()
for i,p in enumerate([
 (76,638,84,634,107,634,122,638,118,649,112,660,119,665,102,669,81,667,73,662,82,659),
 (112,647,119,642,150,641,157,646,163,645,169,650,166,660,153,668,162,674,155,679,132,682,110,679,105,673,118,670),
 (198,647,205,642,225,640,245,644,254,645,258,651,255,660,242,668,254,674,245,680,216,682,195,678,193,674,204,670),
 (247,635,254,632,278,632,286,636,293,637,295,643,291,649,282,654,291,659,279,664,255,664,251,656)]):
 a=empty();poly(a,*p)
 if i in (1,2,3):
  x,y=[(0,0),(157,650),(247,649),(287,638)][i]
  poly(a,x,y,x+6,y+1,x+6,y+6,x-3,y+12,c=0)
 paint=src.copy()
 if i==0 or i==3:
  yy,xx=np.where((a>0)&((np.arange(W)[None,:]>px(112)) if i==0 else (np.arange(W)[None,:]<px(257))))
  paint[yy,xx]=src[yy,px(197 if i==0 else 532)-xx]
 save('cup'+str(i),a,paint)
 cups|=a
for x,y in [(97,637),(131,628),(139,643),(233,642),(264,635)]:line(cups,2.7,x,583,x,y)
oval(cups,138,636,14,9);oval(cups,231,635,18,8)
clean=patch(src,grow(cups,5),6)
save('tea-post',post,clean)
yy,xx=np.where(deck>0)
top=yy<px(687)-((xx/S-178)/124)**2*px(16)
clean[yy[top],xx[top]]=src[px(673)+(yy[top]%29),px(176)+(xx[top]%35)-17]
bot=~top & (yy>px(691)) & (xx>px(80)) & (xx<px(190))
clean[yy[bot],xx[bot]]=src[yy[bot],px(189)+(xx[bot]%53)]
save('tea-deck',deck,clean)

# Left foreground
penguins=empty()
for i,p in enumerate([
(16,731,21,715,28,705,29,692,34,686,44,685,49,690,53,697,50,703,61,720,60,731,54,724,53,751,37,754,24,747,23,724),
(52,746,56,730,60,716,61,704,67,699,75,700,81,706,81,714,89,725,86,740,82,750,68,752,60,747),
(105,737,119,715,121,702,128,694,137,694,144,702,149,704,141,709,157,713,154,719,144,723,145,742,150,753,131,761,113,753,113,738)]):
 a=empty();poly(a,*p);save('penguin'+str(i),a);penguins|=a
ice=empty();poly(ice,19,750,40,744,99,736,141,744,156,755,155,772,145,780,113,786,56,784,28,777,19,769)
icy=src.copy()
yy,xx=np.where((ice>0)&(np.arange(H)[:,None]<px(765)))
icy[yy,xx]=src[px(758)+yy%15,px(85)+xx%16]
save('ice',ice,icy)
cabin=cut('cabin',349,590,389,566,411,565,455,598,452,646,372,651,355,645,356,601)
sleigh=empty()
poly(sleigh,211,738,223,725,247,723,259,716,277,715,283,728,291,722,301,724,311,748,332,761,362,760,370,766,366,785,370,807,365,824,355,829,303,839,276,834,238,814,229,798,223,763,212,765)
for p in [(219,825,236,834,303,867,314,866,321,860,321,835,312,809),(316,834,371,856,380,851,384,841,381,826,367,796),(234,832,243,814),(255,844,264,829),(280,856,290,837),(310,849,306,837),(332,837,341,828),(358,843,353,829)]:
 line(sleigh,3,*p)
save('sleigh',sleigh)
horse=cut('horse',424,824,430,807,434,786,440,788,451,790,467,799,481,816,505,823,523,821,541,825,552,839,558,893,544,871,532,866,505,869,485,871,473,876,459,860,454,840,461,827,445,823,431,829)
legs=empty()
for i,p in enumerate([(464,857,478,865,458,887,466,903,469,906,465,913,450,888,451,881),(471,857,484,855,485,912,480,922,476,918,480,910),(511,860,527,859,534,890,519,921,513,924,514,915,525,890),(531,855,545,855,552,885,553,917,546,927,541,925,547,913,546,886)]):
 a=empty();poly(a,*p);save('leg'+str(i),a);legs|=a
# Rebuild the distant scenery from other parts of the same illustration.
# Work on the fine features at half scale, soften only the repaired pixels.
remove=cups|post|deck|sugar|penguins|ice|cabin|sleigh|horse|legs|canopy|floor|drum
poly(remove,793,552,1131,549,1131,701,790,704)
poly(remove,805,629,1079,621,1073,717,794,703)
poly(remove,137,575,349,562,442,567,440,589,330,599,234,603,132,603)

small=cv.resize(src,(W//3,H//3),interpolation=cv.INTER_AREA)
mask=grow(cv.resize(remove,(W//3,H//3)),4)
bg=cv.inpaint(small,mask,4,cv.INPAINT_NS)
def blend(a,b,m):
 f=m.astype('float32')[:,:,None]/255
 return (a*(1-f)+b*f).astype('uint8')
base=blend(src,cv.resize(bg,(W,H),interpolation=cv.INTER_CUBIC),blur(grow(remove,9),4))
# Skyline, tree line, soft snow haze
Y,X=np.mgrid[:px(606),:px(540)].astype('float32')/S
def sample(x,y):return cv.remap(src,x*S,y*S,cv.INTER_CUBIC,borderMode=cv.BORDER_REFLECT_101)
sky=sample(1504-X*.77,Y*.58)
street=sample(934-X*.78,131+(Y-248)*.69)
trees=sample(1450-X*1.35,176+(Y-478)*.82)
city=blend(sky,street,255*np.clip((Y-305)/68,0,1))
city=blend(city,trees,255*np.clip((Y-457)/56,0,1))
city=blend(blur(city,2),np.full_like(city,[214,172,218]),np.clip(28+26*np.sin(X/55)+38*np.clip((Y-350)/100,0,1),10,100))
cover=empty()
poly(cover,10,286,19,283,39,174,86,87,170,41,250,24,334,27,401,48,458,108,499,192,515,304,498,397,501,487,455,513,452,565,430,584,333,595,164,589,106,526,42,500,37,389,0,376)
oval(cover,277,300,237,273)
oval(cover,77,460,39,47)
cover[:px(606),:px(540)]=blur(cv.resize(cv.resize(cover[:px(606),:px(540)],(540,606)),(px(540),px(606))),12)
b=np.s_[:px(606),:px(540)]
base[b]=blend(base[b],city,cover[b])
# Borrow distant people behind both rides and snow behind the sleigh.
def fill_region(mask,coords,fn,soft=4):
 x0,y0,x1,y1=coords
 sl=np.s_[px(y0):px(y1),px(x0):px(x1)]
 y,x=np.mgrid[px(y0):px(y1),px(x0):px(x1)].astype('float32')/S
 img=fn(x,y)
 mix=blur(grow(mask[sl],6),soft)
 base[sl]=blend(base[sl],blur(img,1.8),mix)
def distant(x,y):
 back=sample(530+(x-750)*.82,206+(y-325)*.77)
 visitors=sample(714+((x-779)%186)*.39,588+(y-559)*.62)
 return blend(blend(back,visitors,np.clip((y-516)/35,0,1)*255),sample(883+x%48,927+(y-700)*.62),np.clip((y-677)/21,0,1)*255)
fill_region(remove,(745,311,1178,769),distant)
def behindCups(x,y):
 distant=sample(369+x*.46,584+(y-573)*.88)
 snow=sample(870+(x%68),896+(y-646)*.71)
 return blend(distant,snow,255*np.clip((y-637)/37,0,1))
fill_region(post|deck|cups|sugar,(40,574,318,717),behindCups)
def snow(x,y):return sample(911+np.sin(x/33+y/28)*30,929+np.cos(y/32+x/83)*19)
fill_region(legs|horse|sleigh|penguins|ice,(6,675,565,936),snow)
# Restore undisturbed paint right up to the silhouette on small moving parts.
restore=empty();poly(restore,0,694,298,709,372,656,568,665,570,945,0,945)
local=grow(legs|horse|sleigh|penguins|ice|deck,5)
base=blend(base,src,blur(restore & ~local,2))
from market import prepare
prepare(src,base,save,empty,poly,px,grow,blur,blend,meta)
cv.imwrite(str(root/'park.jpg'),base,[cv.IMWRITE_JPEG_QUALITY,96])
(root/'layout.json').write_text(json.dumps(meta,indent=1))
cv.imwrite('/tmp/clean.jpg',cv.resize(base,(1517,1018),interpolation=cv.INTER_AREA))
