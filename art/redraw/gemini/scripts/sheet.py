import sys; sys.path.insert(0,'scripts')
from pixtools import *
def sheet(imgs,k=4,gap=6,bg=(60,170,90),base=None):
    H=max(i.shape[0] for i in imgs); W=sum(i.shape[1]+gap for i in imgs)
    out=np.zeros((H*k,W*k,3),np.int32); out[:]=bg
    x=0
    for im in imgs:
        up=upscale(im,k); a=up[...,3:]/255; y0=(H-im.shape[0])*k
        reg=out[y0:y0+up.shape[0],x:x+up.shape[1]]
        out[y0:y0+up.shape[0],x:x+up.shape[1]]=(up[...,:3]*a+reg*(1-a)).astype(int)
        x+=(im.shape[1]+gap)*k
    return out
