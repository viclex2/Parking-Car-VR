# Ajustes que sólo lleva la copia de Android: texturas comprimidas para móvil y más pequeñas, y OpenXR para la Quest.
import sys,re,glob,os,struct
P=sys.argv[1]
s=open(P+'/project.godot').read()
s=s.replace('textures/vram_compression/import_etc2_astc=false','textures/vram_compression/import_etc2_astc=true\ntextures/vram_compression/import_s3tc_bptc=false')
open(P+'/project.godot','w').write(s)
def medida(f):
    d=open(f,'rb').read(400000)
    if d[:4]==b'\x89PNG': return struct.unpack('>II',d[16:24])
    i=2
    while i<len(d)-9:
        if d[i]!=0xFF: i+=1; continue
        m=d[i+1]
        if 0xC0<=m<=0xCF and m not in(0xC4,0xC8,0xCC): h,w=struct.unpack('>HH',d[i+5:i+9]); return w,h
        i+=2+struct.unpack('>H',d[i+2:i+4])[0]
    return 0,0
n=0
for f in glob.glob(P+'/**/*.import',recursive=True):
    if '/android/' in f: continue
    s=open(f).read(); o=f[:-7]
    if 'importer="texture"' not in s or not o.endswith(('.png','.jpg')): continue
    w,h=medida(o)
    if max(w,h)<512 or '/tex/auto_' in o or 'icono' in o: continue
    s=re.sub(r'compress/mode=\d','compress/mode=2',s); s=re.sub(r'mipmaps/generate=\w+','mipmaps/generate=true',s)
    if max(w,h)>1024 and 'rotulos' not in o: s=re.sub(r'process/size_limit=\d+','process/size_limit='+('4096' if 'granada_luz' in o else '1024'),s)
    if re.search(r'_(nor|nor_gl_1k|n|normal|hands_normal)\.(jpg|png)$',o) or 'normal' in o: s=re.sub(r'compress/normal_map=\d','compress/normal_map=1',s)
    open(f,'w').write(s); n+=1
print('texturas ajustadas',n)
