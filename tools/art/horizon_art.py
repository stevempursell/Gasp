import sys
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
P='pictures/'; out=sys.argv[1]
src=Image.open(P+'flagship.png').convert('RGBA'); W,H=src.size
# What stays: the hull below the top of her rails, the mast, and the lamp on it. Balloons and their ropes go.
keep=Image.new('L',(W*2,H*2),0); d=ImageDraw.Draw(keep)
pt=lambda ps:[(x*2,y*2) for x,y in ps]
rail=[(0,305),(14,308),(60,346),(140,366),(212,374),(222,400),(252,412),(384,428),(396,446),(432,480),(520,482),(802,480),(852,432),(872,426),(1050,418),(1056,440),(1120,434),(1236,392),(1250,384)]
d.polygon(pt(rail+[(W,H),(0,H)]),fill=255)
d.polygon(pt([(617,132),(641,132),(649,505),(618,505)]),fill=255)
d.ellipse([(631-15)*2,0,(631+15)*2,30*2],fill=255)
d.polygon(pt([(627,22),(635,22),(640,32),(652,42),(661,54),(672,58),(671,64),(667,67),(657,121),(660,123),(659,129),(647,136),(617,136),(604,129),(603,123),(606,121),(596,67),(592,64),(591,58),(602,54),(611,42),(623,32)]),fill=255)
keep=keep.resize((W,H),Image.LANCZOS)
a=np.array(src).astype(float); m=np.array(keep)/255.0
# The halo is see-through red paint, so inside the lamp's outline only solid paint stays.
solid=np.clip((a[...,3]-200)/50,0,1); yy=np.arange(H)[:,None]
m=np.where(yy<150,m*solid,m); R,G,B=a[...,0],a[...,1],a[...,2]
xx=np.arange(W)[None,:]; hole=np.clip(8.6-np.hypot(xx-631,yy-14.5),0,1)*(yy<23); m=m*(1-hole)
a[...,3]*=m
im=Image.fromarray(a.clip(0,255).astype('uint8'),'RGBA')
im.save(out+'/horizon_hull.png')
k=1800/W; big=im.resize((1800,round(H*k)),Image.LANCZOS)
sheet=Image.new('RGBA',(1880,big.height+40),(222,200,170,255)); sheet.alpha_composite(big,(40,20))
bag=Image.open(P+'parts/wreck_balloon.png').convert('RGBA'); q=np.array(bag).astype(float); q[...,:3]*=[0.80,0.74,0.72]; bag=Image.fromarray(q.astype('uint8'),'RGBA'); print('heap',bag.size)
full=Image.new('RGBA',big.size,(0,0,0,0))
for x,foot,wide,flip,tilt in [(395,640,250,False,0),(690,735,230,True,0),(1010,738,210,False,0),(1285,632,255,True,0)]:
    b=bag.transpose(Image.FLIP_LEFT_RIGHT) if flip else bag
    b=b.resize((wide,round(b.height*wide/b.width)),Image.LANCZOS); full.alpha_composite(b,(x-40,foot-b.height))
full.alpha_composite(big); full.save(out+'/horizon_full.png')
sheet=Image.new('RGBA',(1880,big.height+40),(222,200,170,255)); sheet.alpha_composite(full,(40,20))
rows=[['map','tank','forge','boiler','cargo','storm','sonar'],['cargo','cargo','tank','boiler','cargo','cargo','tank']]
for r in range(2):
    for c in range(7):
        t=Image.open(P+f'rooms/{rows[r][c]}_a.png').convert('RGBA'); t=t.resize((110,round(t.height*110/t.width)),Image.LANCZOS)
        sheet.alpha_composite(t,(525+c*110,775+r*100))
dd=ImageDraw.Draw(sheet)
for x,y in [(580,865),(800,965),(1000,745)]: dd.rectangle([x-9,y-60,x+9,y],outline=(0,220,255),width=3)
sheet.save(out+'/horizon_sheet3.png'); full.crop((820,0,1000,240)).resize((720,960),Image.LANCZOS).save(out+'/horizon_lamp.png')
