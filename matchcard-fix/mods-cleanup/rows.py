import sys; import os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from fbdump import *
def rows(p,field=0):
    b=open(p,'rb').read(); root=u32(b,0); f=table(b,root); vp=f[field]; v=vp+u32(b,vp); n=u32(b,v)
    out=[]
    for k in range(n):
        ep=v+4+4*k; e=ep+u32(b,ep); fl=table(b,e)
        out.append({i:(u32(b,p) if p+4<=len(b) else None) for i,p in fl.items()})
    return out
