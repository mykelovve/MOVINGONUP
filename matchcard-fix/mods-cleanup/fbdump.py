import struct,sys
def u32(b,o): return struct.unpack_from('<I',b,o)[0]
def i32(b,o): return struct.unpack_from('<i',b,o)[0]
def u16(b,o): return struct.unpack_from('<H',b,o)[0]
def table(b,t):
    vt=t-i32(b,t); vl=u16(b,vt); n=(vl-4)//2
    fields={}
    for i in range(n):
        fo=u16(b,vt+4+2*i)
        if fo: fields[i]=t+fo
    return fields
def guess(b,pos,depth,maxd=6):
    # try: offset -> vector of tables / string / table
    v=u32(b,pos); tgt=pos+v
    if 0<v and tgt+4<=len(b):
        ln=u32(b,tgt)
        # string?
        if 0<ln<512 and tgt+4+ln<len(b) and b[tgt+4+ln]==0 and all(32<=c<127 for c in b[tgt+4:tgt+4+ln]):
            return 'str', b[tgt+4:tgt+4+ln].decode()
        # vector of offsets to tables?
        if 0<ln<5000 and tgt+4+4*ln<=len(b):
            ok=True; items=[]
            for k in range(ln):
                ep=tgt+4+4*k; e=ep+u32(b,ep)
                if not (e+4<=len(b)): ok=False;break
                vt=e-i32(b,e)
                if not (0<=vt<len(b)-4): ok=False;break
                vl=u16(b,vt)
                if not (4<=vl<200 and vl%2==0): ok=False;break
                items.append(e)
            if ok and depth<maxd: return 'vec', items
        if depth<maxd:
            vt=tgt-i32(b,tgt)
            if 0<=vt<len(b)-4:
                vl=u16(b,vt)
                if 4<=vl<200 and vl%2==0 and vt!=tgt: return 'tab', tgt
    return None
def dump(b,t,ind=0,depth=0):
    f=table(b,t)
    for i,p in sorted(f.items()):
        g=guess(b,p,depth) if p+4<=len(b) else None
        raw=u32(b,p) if p+4<=len(b) else None
        pre='  '*ind+f'f{i}:'
        if g and g[0]=='str': print(pre,repr(g[1]))
        elif g and g[0]=='vec':
            print(pre,f'[{len(g[1])} tables]')
            for k,e in enumerate(g[1]):
                print('  '*ind+f'  [{k}]'); dump(b,e,ind+2,depth+1)
        elif g and g[0]=='tab':
            print(pre,'table'); dump(b,g[1],ind+1,depth+1)
        else: print(pre,raw, hex(raw) if raw is not None else '')
if __name__=='__main__':
    b=open(sys.argv[1],'rb').read(); print('ident',b[4:8]); dump(b,u32(b,0))
