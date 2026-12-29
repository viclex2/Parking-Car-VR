"""Mapa de luz de toda la ciudad a 2 m: farolas, hasta qué altura llega la sombra y cuánto cielo se ve."""
from edif_h import *
from scipy.ndimage import gaussian_filter,shift
from PIL import Image,ImageDraw
NY_,NX_=4096,7168;PX=2.;X_,Y_=-10240,-4096+60          # origen oeste, sur
VOL=pickle.load(open('vol.pkl','rb'));FA=np.load('farolas.npy')
gx=X_+(np.arange(NX_)+.5)*PX;gy=Y_+(np.arange(NY_)+.5)*PX;G=np.concatenate([alto(*np.meshgrid(gx,q)).astype(np.float32) for q in np.array_split(gy,16)])
top=Image.new('F',(NX_,NY_),0);dr=ImageDraw.Draw(top)
for s in sorted(VOL,key=lambda s:s[1]):
    c=np.array(s[0].exterior.coords);z=float(np.median(alto(*c.T)))+s[1];dr.polygon([((x-X_)/PX-.5,(y-Y_)/PX-.5) for x,y in c],fill=z)
top=np.maximum(np.array(top),G)
sol=np.array([.612,-.275,.742]);sol/=np.linalg.norm(sol);h=np.hypot(sol[0],sol[1]);u=sol[:2]/h;tg=sol[2]/h;print('altura del sol',np.degrees(np.arctan(tg)))
def mueve(a,dx,dy):
    """a en (x+dx, y+dy), al píxel más cercano"""
    i,j=int(round(dx/PX)),int(round(dy/PX));o=np.roll(a,(-j,-i),(0,1));return o
S=np.full_like(G,-1e3)
for k in np.arange(1,46):
    d=k*PX*1.0;S=np.maximum(S,mueve(top,u[0]*d,u[1]*d)-d*tg)
sh=np.clip(S-G,0,40);hor=np.zeros_like(G)
for a in np.arange(8)*np.pi/4:
    m=np.zeros_like(G)
    for d in(3,6,9,13,18,25,34):m=np.maximum(m,(mueve(top,np.cos(a)*d,np.sin(a)*d)-G)/d)
    hor+=1-m/np.sqrt(1+m*m)
ao=hor/8;print('cielo visto',np.percentile(ao,[1,10,50,90]))
dentro_=top>G+1                                  # bajo los edificios: se copia lo de fuera para que no manche los bordes
from scipy.ndimage import distance_transform_edt
_,(iy,ix)=distance_transform_edt(dentro_,return_indices=True);ao=ao[iy,ix];sh=sh[iy,ix]
L=np.zeros((NY_,NX_),np.float32);fx,fy=((FA[:,0]-X_)/PX).astype(int),((FA[:,1]-Y_)/PX).astype(int);np.add.at(L,(fy.clip(0,NY_-1),fx.clip(0,NX_-1)),1.)
L=gaussian_filter(L,2.2)*2*np.pi*2.2**2*.62+gaussian_filter(L,6)*2*np.pi*36*.16;L=np.clip(L,0,1)
# fuera del borde no hay repetición
im=np.stack([L,sh/40,ao],-1)[::-1];Image.fromarray((np.clip(im,0,1)*255).astype(np.uint8)).save('/home/claude/game/assets/granada_luz.png')
print('caja',X_,-(Y_+NY_*PX),NX_*PX,NY_*PX)
