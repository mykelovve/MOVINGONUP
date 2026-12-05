# Builds the slot-order fix for Moving Renders 4.30 (6 Nov 2026 build entry already patched).
import sys, struct, keystone, capstone, hashlib
src, dst = sys.argv[1], sys.argv[2]
b = bytearray(open(src, 'rb').read())
f = lambda r: r - 0x1000 + 0x400
BASE, V1, V2 = 0x137c8, 0x3d77c, 0x3d780
CAVE = 0xdc70
ks = keystone.Ks(keystone.KS_ARCH_X86, keystone.KS_MODE_64)
def asm(code, addr):
    enc, _ = ks.asm(code, addr); return bytes(enc)
# lookup: ecx = match slot -> rax = character object of that slot (or 0). Keeps every other register.
lookup = f"""
 push rdx
 push rcx
 mov ecx, ecx
 mov eax, dword ptr [rip + {V1 - 0}]
"""
# keystone rip-relative: write as absolute and let it compute -> use [rel] trick via explicit addresses
code = f"""
lookup:
 push rdx
 push rcx
 mov ecx, ecx
 mov eax, dword ptr [{V1:#x}]
 add rax, qword ptr [{BASE:#x}]
 cmp ecx, dword ptr [rax + 0x800]
 jae zero
 mov ecx, dword ptr [rax + rcx*8 + 4]
 cmp ecx, 0xff
 jae zero
 mov edx, dword ptr [{V2:#x}]
 add rdx, qword ptr [{BASE:#x}]
 mov rax, qword ptr [rdx + rcx*8]
 jmp done
zero:
 xor eax, eax
done:
 pop rcx
 pop rdx
 ret
s1:
 push rax
 push rcx
 mov ecx, r14d
 call lookup
 mov rbx, rax
 pop rcx
 pop rax
 test rbx, rbx
 ret
s2:
 push rax
 push rcx
 xor ecx, ecx
 call lookup
 mov rdi, rax
 pop rcx
 pop rax
 test rdi, rdi
 ret
s3:
 push rax
 push rcx
 mov ecx, r13d
 call lookup
 mov r14, rax
 pop rcx
 pop rax
 test r14, r14
 ret
s4:
 push rcx
 mov ecx, r13d
 call lookup
 mov rbx, rax
 pop rcx
 mov eax, r13d
 test rbx, rbx
 ret
"""
ks.syntax = keystone.KS_OPT_SYNTAX_INTEL
# make absolute [addr] rip-relative
code = code.replace(f'[{V1:#x}]', f'[rip + {V1:#x}]').replace(f'[{V2:#x}]', f'[rip + {V2:#x}]').replace(f'[{BASE:#x}]', f'[rip + {BASE:#x}]')
cave = bytearray(asm(code, CAVE))
md0 = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_64)
for i in md0.disasm(bytes(cave), CAVE):
    if 'rip + ' in i.op_str:
        tgt = int(i.op_str.split('rip + ')[1].split(']')[0], 16)
        o = i.address - CAVE + i.size - 4
        struct.pack_into('<i', cave, o, tgt - (i.address + i.size))
cave = bytes(cave)
# verify rip targets with capstone
md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_64)
labels = {}
for i in md.disasm(cave, CAVE):
    t = ''
    if 'rip + ' in i.op_str:
        d = int(i.op_str.split('rip + ')[1].split(']')[0], 16); t = hex(i.address + i.size + d)
    print(hex(i.address), i.mnemonic, i.op_str, t)
assert len(cave) < 0x190 and all(x == 0xcc for x in b[f(CAVE):f(CAVE) + len(cave)])
# stub addresses
def find_after(pat):
    return CAVE + cave.index(asm(pat, 0))
s1 = find_after("push rax; push rcx; mov ecx, r14d")
s2 = find_after("push rax; push rcx; xor ecx, ecx")
s3 = find_after("push rax; push rcx; mov ecx, r13d")
s4 = find_after("push rcx; mov ecx, r13d; call 0")  if False else None
for i in md.disasm(cave, CAVE):
    pass
# s4: locate 'push rcx' followed by 'mov ecx, r13d' not preceded by push rax
ins = list(md.disasm(cave, CAVE))
for k, i in enumerate(ins):
    if i.mnemonic == 'push' and i.op_str == 'rcx' and ins[k+1].op_str == 'ecx, r13d' and ins[k-1].op_str != 'rax':
        s4 = i.address
print('stubs', hex(s1), hex(s2), hex(s3), hex(s4))
sites = [  # (rva, original bytes, new code)
 (0xb283, '4a8b1cf34885db74c4', f"call {s1:#x}; je 0xb250; nop; nop"),
 (0xb5be, '488b3f4885ff', f"call {s2:#x}; nop"),
 (0xb504, '4f8b34ee4d85f6', f"call {s3:#x}; nop; nop"),
 (0xb887, '4489e8488b1cc34885db', f"call {s4:#x}; nop; nop; nop; nop; nop"),
]
for rva, orig, new in sites:
    o = bytes.fromhex(orig); cur = bytes(b[f(rva):f(rva) + len(o)])
    assert cur == o, (hex(rva), cur.hex())
    nb = asm(new, rva); assert len(nb) == len(o), (hex(rva), len(nb), len(o))
    b[f(rva):f(rva) + len(o)] = nb
    print(hex(rva), o.hex(), '->', nb.hex())
b[f(CAVE):f(CAVE) + len(cave)] = cave
# .text VirtualSize -> cover the cave
pe = struct.unpack_from('<I', b, 0x3c)[0]; opt = struct.unpack_from('<H', b, pe + 20)[0]
sh = pe + 24 + opt
assert b[sh:sh + 5] == b'.text'
struct.pack_into('<I', b, sh + 8, 0xce00)
open(dst, 'wb').write(b)
print('fp', hashlib.sha256(b).hexdigest()[:16].upper())
