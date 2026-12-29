import subprocess,numpy as np,tifffile
from pyproj import Transformer
T=Transformer.from_crs(4326,25830,always_xy=True)
ox,oy=T.transform(-3.5986,37.1745);print('origen',ox,oy)
ox,oy=round(ox),round(oy);open('origen.txt','w').write(f'{ox} {oy}')
a=T.transform(-3.64,37.14);b=T.transform(-3.56,37.2102);print(np.array(a)-(ox,oy),np.array(b)-(ox,oy))
def pide(cov,x0,x1,y0,y1,f):
    u=f'https://servicios.idee.es/wcs-inspire/mdt?service=WCS&request=GetCoverage&version=2.0.1&CoverageId={cov}&subset=x({x0},{x1})&subset=y({y0},{y1})&format=image/tiff'
    r=subprocess.run(['curl','-sSL','-m','200','-o',f,'-w','%{http_code} %{content_type}',u],capture_output=True,text=True);print(cov,r.stdout,r.stderr[:100])
    try:
        z=tifffile.imread(f);print(z.shape,np.nanmin(z[z>-100]),np.nanmax(z))
    except Exception as e:print(e,open(f,'rb').read(400))
pide('Elevacion25830_5',ox-10300,ox+4300,oy-4600,oy+4600,'mdt5.tif')
#pide('Elevacion25830_200',ox-60000,ox+60000,oy-60000,oy+60000,'mdt200.tif')
#pide('Elevacion25830_25',ox-16000,ox+16000,oy-16000,oy+16000,'mdt25.tif')
