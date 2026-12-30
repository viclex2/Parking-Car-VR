"""Relieve de 2 m (MDT02, IGN, CC BY 4.0), por trozos."""
import subprocess,numpy as np,tifffile,os,time
ox,oy=map(int,open('origen.txt').read().split());S=1460
W,H=14600,9200;A=np.zeros((H//2,W//2),np.float32)
for i in range(10):
    for j in range(7):
        x0=ox-10300+i*S;y0=oy-4600+j*S;x1=x0+S;y1=min(y0+S,oy+4600);f=f'mdt/{i}_{j}.asc';os.makedirs('mdt',exist_ok=True)
        if y1<=y0:continue
        for k in range(4):
            if os.path.exists(f) and os.path.getsize(f)>20000:break
            u=f'https://servicios.idee.es/wcs-inspire/mdt?service=WCS&request=GetCoverage&version=2.0.1&CoverageId=Elevacion25830_2&subset=x({x0},{x1})&subset=y({y0},{y1})&format=application/asc&scalesize=x({S//2}),y({(y1-y0)//2})'
            r=subprocess.run(['curl','-sSL','-m','200','-o',f,'-w','%{http_code}',u],capture_output=True,text=True);time.sleep(1)
        t=open(f,'rb').read().decode('latin1');k=t.index('cellsize');L=t[k:].split('\n--wcs')[0].split();cs=float(L[1]);L=L[2:];L=L[2:] if L[0].startswith('NODATA') else L;z=np.array(L,np.float32).reshape((y1-y0)//2,S//2)[::-1]
        if i==0 and j==0:print(z.shape,z.dtype,z[:2,:8])
        a=(y0-oy+4600)//2;b=(x0-ox+10300)//2;h,w=(y1-y0)//2,S//2
        if z.shape!=(h,w):print(i,j,z.shape,(h,w));z=z[:h,:w];z=np.pad(z,((0,h-z.shape[0]),(0,w-z.shape[1])),mode='edge')
        A[a:a+h,b:b+w]=z
print(A.shape,A.min(),A.max(),'decimales',np.abs(A-np.round(A)).mean(),'huecos',(A<100).sum());np.save('mdt2.npy',A)
