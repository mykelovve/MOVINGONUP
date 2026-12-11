import sys,struct,zlib,marshal
exe,src,out=sys.argv[1:4]
d=open(exe,'rb').read()
MAG=b'MEI\x0c\x0b\x0a\x0b\x0e'
ci=d.rfind(MAG); ck=d[ci:ci+88]
magic,ln,toc,tocl,pyv=struct.unpack('!8sIIII',ck[:24]); pylib=ck[24:88]
start=ci+88-ln; overlay=d[:start]; arc=d[start:ci+88]
ents=[]; p=toc
while p<toc+tocl:
    el,pos,cl,ul,cf,tc=struct.unpack('!IIIIBc',arc[p:p+18]); name=arc[p+18:p+el].rstrip(b'\0')
    ents.append([name,cf,tc,arc[pos:pos+cl],ul]); p+=el
code=compile(open(src,encoding='utf-8').read(),'boothlab_discovery.py','exec')
raw=marshal.dumps(code); hit=0
for e in ents:
    if e[0]==b'boothlab_discovery': e[3]=zlib.compress(raw,9); e[4]=len(raw); e[1]=1; hit+=1
assert hit==1
body=b''; tocb=b''
for name,cf,tc,data,ul in ents:
    pos=len(body); body+=data
    nm=name+b'\0'; el=18+len(nm); pad=(16-el%16)%16; nm+=b'\0'*pad; el+=pad
    tocb+=struct.pack('!IIIIBc',el,pos,len(data),ul,cf,tc)+nm
tp=len(body); total=tp+len(tocb)+88
cookie=struct.pack('!8sIIII',MAG,total,tp,len(tocb),pyv)+pylib
open(out,'wb').write(overlay+body+tocb+cookie); print('ok',len(ents),'entries')
