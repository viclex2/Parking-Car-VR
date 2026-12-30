"""Foto aérea PNOA (IGN, CC BY 4.0) en cuadros de 512 m a 25 cm."""
import os,time,urllib.request,math
os.chdir('/home/claude/granada')
ox,oy=map(int,open('origen.txt').read().split());n=0
from itertools import product
for i,j in product(range(-20,7),range(-8,8)):
    x0,y0=i*512,j*512;x1,y1=x0+512,y0+512
    if x1<-10000 or x0>3400 or y1<-3750 or y0>3880 or (x1<-3650 and (y1<-2600 or y0>2800)):continue
    f=f'orto/{i}_{j}.jpg'
    if os.path.exists(f):continue
    u=f'https://www.ign.es/wms-inspire/pnoa-ma?service=WMS&version=1.1.1&request=GetMap&layers=OI.OrthoimageCoverage&styles=&srs=EPSG:25830&bbox={ox+x0},{oy+y0},{ox+x1},{oy+y1}&width=2048&height=2048&format=image/jpeg'
    for k in range(4):
        try:
            b=urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'AparcarVR-mapa/1.0 (juego libre; uso puntual)'}),timeout=120).read()
            if b[:2]==b'\xff\xd8':open(f,'wb').write(b);n+=1;break
        except Exception as e:print(i,j,e,flush=True)
        time.sleep(8*(k+1))
    time.sleep(1)
print('hecho',n,flush=True)
