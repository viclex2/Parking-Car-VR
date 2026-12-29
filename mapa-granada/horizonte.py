"""Montes reales alrededor (Sierra Nevada incluida) en una malla de anillos."""
from edif_h import *
import tifffile,struct
from scipy.ndimage import map_coordinates,gaussian_filter
a=tifffile.imread('mdt25.tif').astype(float)[::-1];b=tifffile.imread('mdt200.tif').astype(float)[::-1]
def z(x,y):
    q=map_coordinates(b,[(y+60000)/200-.5,(x+60000)/200-.5],order=1,mode='nearest');r=map_coordinates(a,[(y+16000)/25-.5,(x+16000)/25-.5],order=1,mode='nearest');k=np.clip((15500-np.maximum(abs(x),abs(y)))/1500,0,1);return q*(1-k)+r*k
A=np.linspace(0,2*np.pi,721);R=np.geomspace(700,52000,150);AA,RR=np.meshgrid(A,R);X,Y=RR*np.cos(AA),RR*np.sin(AA);Z=z(X,Y)
e=60+RR*.004;n=np.stack([-(z(X+e,Y)-z(X-e,Y))/(2*e),-(z(X,Y+e)-z(X,Y-e))/(2*e),np.ones_like(X)],-1);n/=np.linalg.norm(n,axis=-1,keepdims=True)
nieve=np.clip((Z-2350+250*n[...,1])/450,0,1)*np.clip((n[...,2]-.55)/.25,0,1);monte=np.clip((Z-900)/900,0,1)[...,None];rn=np.random.default_rng(1).random(Z.shape)[...,None]
c=np.array([.30,.29,.19])*(1-monte)+np.array([.20,.21,.145])*monte;roca=np.clip((Z-1900)/600,0,1)[...,None];c=c*(1-roca)+np.array([.33,.31,.29])*roca;c=c*(.95+.1*rn);c=c*(1-nieve[...,None])+np.array([.86,.89,.95])*nieve[...,None]
# la ciudad llega hasta unos 4 km: ahí dentro el anillo queda por debajo
Z=Z-650-np.clip(np.minimum(np.minimum(3700-X,X+10300),4200-abs(Y))/400,0,1)*1.2
m,k=Z.shape;i=np.arange((m-1)*k).reshape(m-1,k)[:,:-1].reshape(-1);I=np.stack([i,i+k,i+1,i+1,i+k,i+k+1],1).reshape(-1)
V=np.stack([X,Z,-Y],-1).reshape(-1,3).astype(np.float32);N_=np.stack([n[...,0],n[...,2],-n[...,1]],-1).reshape(-1,3).astype(np.float32);C=np.concatenate([c,np.ones((*c.shape[:2],1))],-1).reshape(-1,4).astype(np.float32)
T=V[I].reshape(-1,3,3);f=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])[:,1]>0;J=I.reshape(-1,3).copy();J[f]=J[f][:,::-1]
open('hor.bin','wb').write(struct.pack('<2i',len(V),J.size)+V.tobytes()+N_.tobytes()+C.tobytes()+J.astype(np.int32).tobytes());print(len(V),J.size//3,Z.max())
