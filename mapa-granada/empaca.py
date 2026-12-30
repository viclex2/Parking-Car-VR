"""Junta todo por teselas: una malla por tesela para Godot y un archivo de datos (choques, plazas, árboles, farolas)."""
from edif_h import *
import struct,zlib,os,glob
TA=200;ZB=650.;ZM,ZW=pickle.load(open('zanja_malla.pkl','rb'));OUT='/home/claude/granada/bin';os.makedirs(OUT,exist_ok=True);[os.remove(f) for f in glob.glob(OUT+'/*')]
R0={**pickle.load(open('suelo_0.pkl','rb')),**pickle.load(open('suelo_1.pkl','rb'))};print('teselas',len(R0))
WA=np.load('paredes.npy');TE=np.load('tejados.npy');PI=np.load('pinta.npy');AR=np.load('arboles.npy');FA=np.load('farolas.npy');SP,ZON,BAN=pickle.load(open('plazas.pkl','rb'));PU=pickle.load(open('puentes.pkl','rb'));D,SEM,U,TR_,gr,radio=pickle.load(open('carriles.pkl','rb'))
URB=pickle.load(open('urb.pkl','rb'));shapely.prepare(URB)
def celda(x,y):return np.floor(np.asarray(x)/TA).astype(int),np.floor(np.asarray(y)/TA).astype(int)
def por(x,y):
    i,j=celda(x,y);d=defaultdict(list);o=np.lexsort((j,i));k=np.stack([i[o],j[o]],1);c=np.flatnonzero(np.any(np.diff(k,axis=0),axis=1))+1
    return {tuple(k[s[0]]):o[s[0]:s[1]] for s in zip(np.r_[0,c],np.r_[c,len(o)])} if len(o) else {}
pw=por((WA[:,0]+WA[:,2])/2,(WA[:,1]+WA[:,3])/2);pt=por(TE[:,[0,3,6]].mean(1),TE[:,[1,4,7]].mean(1));pp=por(PI[:,[0,4]].mean(1),PI[:,[1,5]].mean(1));pa=por(AR[:,0],AR[:,1]);pf=por(FA[:,0],FA[:,1]);SPA=np.array([(s[0],s[1],s[2],s[3],s[4],{'linea':0,'bateria':1,'espiga':2}[s[5]]) for s in SP],np.float32);ps=por(SPA[:,0],SPA[:,1]);BA=np.load('balcones.npy');BA[:,4]-=ZB;pb=por(BA[:,[0,2]].mean(1),BA[:,[1,3]].mean(1))
def nterr(x,y):
    e=2.;dx=(alto(x+e,y)-alto(x-e,y))/(2*e);dy=(alto(x,y+e)-alto(x,y-e))/(2*e);n=np.stack([-dx,-dy,np.ones_like(dx)],-1);return n/np.linalg.norm(n,axis=-1,keepdims=True)
def sube(x,y):return np.where(shapely.contains_xy(URB,x,y),.12,.02)
# tableros por tesela (por tramo de 8 m)
TAB=defaultdict(list)
TABQ=[]
for iq,q in enumerate(PU):
    p,z,hw=q['p'],q['z'],q['hw']+.35
    d=np.gradient(p,axis=0);d/=np.linalg.norm(d,axis=1,keepdims=True)+1e-9;n=np.stack([d[:,1],-d[:,0]],1)
    for k in range(len(p)-1):
        i,j=celda(*(p[k]+p[k+1])/2);TAB[int(i),int(j)].append((p[k]-n[k]*hw,p[k]+n[k]*hw,p[k+1]+n[k+1]*hw,p[k+1]-n[k+1]*hw,z[k],z[k+1],iq))
PUP=[(LineString(q['p']).buffer(q['hw']+.1,cap_style=2),q) for q in PU];TPU=shapely.STRtree([a for a,_ in PUP]);_V=pickle.load(open('vias.pkl','rb'))[0];CAL_=[LineString([P[k] for k in v['n']]).buffer(v['hw'],cap_style=2) for v in _V if not v['pue'] and not v['tun']];TCA=shapely.STRtree(CAL_);MUP=defaultdict(list)
def libre_(m,n,z,yo):
    p=Point(m+n*.75)
    for k in TPU.query(p,predicate='intersects'):
        q=PUP[k][1]
        if k!=yo and abs(np.interp(LineString(q['p']).project(p),np.r_[0,np.cumsum(np.linalg.norm(np.diff(q['p'],axis=0),axis=1))],q['z'])-z)<1.5:return False
    return not(len(TCA.query(p,predicate='intersects')) and abs(float(alto(*p.coords[0]))-z)<1.2)
def _col(C,f,n):
    C=np.asarray(C,np.float32)
    if C.ndim==3:C=C.copy();C[f]=C[f][:,::-1];return C.reshape(-1,3)
    return np.broadcast_to(C.reshape(-1,1,3) if C.ndim>1 else C,(n,3,3)).reshape(-1,3)
def tri2(P3,N3,C,la,out,lz=None):
    """P3 (n,3,3) hacia arriba o con normal N3; se deja en el sentido horario que quiere Godot"""
    if not len(P3):return
    n=np.cross(P3[:,1]-P3[:,0],P3[:,2]-P3[:,0]);m=N3.mean(1) if N3.ndim==3 else N3;f=(n*m).sum(1)>0;P3=P3.copy();P3[f]=P3[f][:,::-1];lz=np.ones(P3.shape[:2]) if lz is None else np.array(lz);lz[f]=lz[f][:,::-1];N3=np.broadcast_to(N3 if N3.ndim==3 else N3[:,None],P3.shape).copy()
    N3[f]=N3[f][:,::-1];out.append((P3.reshape(-1,3),N3.reshape(-1,3),_col(C,f,len(P3)),np.broadcast_to(np.asarray(la).reshape(-1,1),(len(P3),3)).reshape(-1),lz.reshape(-1)))
EX=np.load('extra.npz');XT,XC,XL=EX['t'],EX['c'],EX['l'];_c=np.floor(XT[:,:,:2].mean(1)/TA).astype(int);_o=np.lexsort((_c[:,1],_c[:,0]));_k=_c[_o];_s=np.r_[0,np.flatnonzero(np.any(np.diff(_k,axis=0),axis=1))+1,len(_o)];pex={tuple(int(q) for q in _k[a]):_o[a:b] for a,b in zip(_s,_s[1:])};XJ=EX['cj'];pxj=por(XJ[:,0],XJ[:,1])
NV=NI=0;IDX=[];dat=bytearray();ntot=Counter()
CAP=lambda a:np.asarray(a,np.float32)
for (i,j),(su,cu,ma) in sorted(R0.items()):
    ox_,oy_=(i+.5)*TA,(j+.5)*TA;K=[]
    for t,la,c,nv in su:
        if not len(t):continue
        x,y=t[...,0],t[...,1];z=alto(x,y)-ZB
        if nv==1:z=z+sube(x,y)
        elif nv==2:z=z-.25
        elif nv==3:z=z+.06
        tri2(np.stack([x-ox_,y-oy_,z],-1),nterr(x,y),c,la if la>=0 else 10,K)
    if len(cu):
        a,b=cu[:,:2],cu[:,2:];za,zb=alto(*a.T)-ZB,alto(*b.T)-ZB;d=b-a;d/=np.linalg.norm(d,axis=1,keepdims=True);n=np.stack([d[:,1],-d[:,0],np.zeros(len(d))],1);o=np.array([ox_,oy_]);h=.125
        p=lambda q,z:np.column_stack([q-o,z]);q=np.stack([np.stack([p(a,za-.03),p(b,zb-.03),p(b,zb+h)],1),np.stack([p(a,za-.03),p(b,zb+h),p(a,za+h)],1)],1).reshape(-1,3,3);tri2(q,np.repeat(n,2,0),(.46,.45,.42),6,K);w=n[:,:2]*-.17;t=np.stack([np.stack([p(a,za+h),p(b,zb+h),p(b+w,zb+h)],1),np.stack([p(a,za+h),p(b+w,zb+h),p(a+w,za+h)],1)],1).reshape(-1,3,3);tri2(t,np.repeat(np.array([[0,0,1.]]),len(t),0),(.50,.49,.46),6,K)
    for A,B,C,E_,z0,z1,iq in TAB.get((i,j),[]):
        o=np.array([ox_,oy_]);z0-=ZB;z1-=ZB;f=lambda q,z:np.array([*(q-o),z]);up=np.array([[0,0,1.]])
        for qs,no,co,la in(((f(A,z0+.01),f(B,z0+.01),f(C,z1+.01),f(E_,z1+.01)),up,(.13,.13,.135),100),((f(A,z0-.9),f(B,z0-.9),f(C,z1-.9),f(E_,z1-.9)),-up,(.30,.295,.28),106)):
            tri2(np.array([[qs[0],qs[1],qs[2]],[qs[0],qs[2],qs[3]]]),np.repeat(no,2,0),co,la,K)
        for (a,b),s in(((A,E_),-1),((B,C),1)):
            d=(b-a)/(np.linalg.norm(b-a)+1e-9);nn=np.array([[d[1]*s,-d[0]*s,0]]);m_=(a+b)/2;n_=nn[0,:2]*(1 if (m_-(A+B+C+E_)/4)@nn[0,:2]>0 else -1);lib=libre_(m_,n_,(z0+z1)/2+ZB,iq)
            if lib:c_=m_-n_*.12;MUP[i,j].append((*c_,np.linalg.norm(b-a)/2,math.atan2(d[1],d[0]),min(z0,z1)-.3,max(z0,z1)+.9))
            for sg,(ya,yb) in((1,(-.95,.85 if lib else .02)),(-1,(-.0,.85))):
                if sg<0 and not lib:continue
                q=(f(a,z0+ya),f(b,z1+ya),f(b,z1+yb),f(a,z0+yb));tri2(np.array([[q[0],q[1],q[2]],[q[0],q[2],q[3]]]),np.repeat(nn*sg,2,0),(.42,.41,.38),6,K)
    for P3,N3,c,la,lz in ZM.get((i,j),[]):tri2(P3-(ox_,oy_,ZB),N3,c,la,K,lz)
    r=pt.get((i,j))
    if r is not None:
        T=TE[r];p=np.stack([T[:,0:3],T[:,3:6],T[:,6:9]],1).astype(float)-(ox_,oy_,ZB);n=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]);l=np.linalg.norm(n,axis=1);ok=l>1e-4;p,n,T=p[ok],n[ok]/l[ok][:,None],T[ok];n*=np.sign(n[:,2:]+1e-9);tri2(p,n,T[:,10:13],T[:,9]+100,K)
    def junta(K):
        P=np.concatenate([k[0] for k in K]);N_=np.concatenate([k[1] for k in K]);C=np.concatenate([k[2] for k in K]);L=np.concatenate([k[3] for k in K]);A_=np.concatenate([k[4] for k in K])
        k=np.column_stack([np.round(P*200),np.round(N_*60),np.round(np.clip(C/1.3,0,1)*255),L,np.round(A_*60)]).astype(np.int32);_,f,inv=np.unique(k,axis=0,return_index=True,return_inverse=True);return P[f],N_[f],C[f],L[f],A_[f],inv.reshape(-1)
    P_,N_,C_,L_,Z_,I_=junta(K)
    g3=lambda a:np.stack([a[:,0],a[:,2],-a[:,1]],1).astype(np.float32)
    s0=(g3(P_),g3(N_),np.column_stack([np.clip(C_/1.3,0,1),Z_]).astype(np.float32),np.column_stack([L_%100,L_//100,np.zeros((len(L_),2))]).astype(np.uint8),I_.astype(np.int32))
    r=pex.get((int(i),int(j)))
    if r is not None:                           # lo que sobresale de las casas va en su propia malla, que sólo se carga de cerca
        KX=[];p=XT[r].astype(float)-(ox_,oy_,ZB);n=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]);l=np.linalg.norm(n,axis=1);ok=l>1e-5;n=n[ok]/l[ok][:,None]
        tri2(p[ok],n,XC[r][ok],XL[r][ok],KX);PX,NX_,CX,LX,ZX,IX=junta(KX);PX=np.asarray(PX);x_=(g3(PX),g3(NX_),np.column_stack([np.clip(CX/1.3,0,1),ZX]).astype(np.float32),np.column_stack([LX%100,np.full(len(LX),2),np.zeros((len(LX),2))]).astype(np.uint8),IX.astype(np.int32))
        with open(f'{OUT}/x_{i}_{j}.bin','wb') as fo:
            fo.write(struct.pack('<6i',len(PX),len(IX),0,0,0,0));[fo.write(a.tobytes()) for a in x_]
        ntot['vx']+=len(PX)
    # fachadas
    r=pw.get((i,j));w=WA[r] if r is not None else WA[:0];m=len(w);p=np.zeros((m,4,3));uv=np.zeros((m,4,2));a,b=w[:,0:2]-(ox_,oy_),w[:,2:4]-(ox_,oy_)
    p[:,0,:2]=p[:,3,:2]=a;p[:,1,:2]=p[:,2,:2]=b;p[:,0,2]=w[:,4]-ZB;p[:,1,2]=w[:,5]-ZB;p[:,2:,2]=w[:,6:7]-ZB;uv[:,1:3,0]=w[:,7:8];uv[:,0,1]=w[:,8];uv[:,1,1]=w[:,9];uv[:,2:,1]=w[:,10:11]
    d=b-a;d/=np.linalg.norm(d,axis=1,keepdims=True)+1e-9;n=np.stack([d[:,1],-d[:,0],np.zeros(m)],1);cc=np.column_stack([w[:,11:14],np.clip(w[:,10]/20,0,1)]);cu0=np.column_stack([w[:,14],w[:,15],w[:,16],w[:,17]])
    ix=(np.arange(m)[:,None]*4+np.array([0,2,1,0,3,2])).reshape(-1)
    s1=(g3(p.reshape(-1,3)),g3(np.repeat(n,4,0)),np.repeat(cc,4,0).astype(np.float32),np.repeat(cu0,4,0).astype(np.uint8),ix.astype(np.int32),uv.reshape(-1,2).astype(np.float32))
    # pintura
    r=pp.get((i,j));w=PI[r] if r is not None else PI[:0];m=len(w);q=w[:,:8].reshape(-1,2).astype(float);z=(np.where(np.isnan(w[:,9:13].reshape(-1)),alto(q[:,0],q[:,1]),w[:,9:13].reshape(-1))-ZB+.014) if m else np.zeros(0);nn=nterr(q[:,0],q[:,1]) if m else np.zeros((0,3))
    s2=(g3(np.column_stack([q-(ox_,oy_),z])),g3(nn),(np.arange(m)[:,None]*4+np.array([0,1,2,0,2,3])).reshape(-1).astype(np.int32))
    if m:                                       # sentido
        t=s2[0][s2[2]].reshape(-1,3,3);n=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);f=n[:,1]>0;I=s2[2].reshape(-1,3).copy();I[f]=I[f][:,::-1];s2=(s2[0],s2[1],I.reshape(-1))
    with open(f'{OUT}/{i}_{j}.bin','wb') as fo:
        fo.write(struct.pack('<6i',len(s0[0]),len(s0[4]),len(s1[0]),len(s1[4]),len(s2[0]),len(s2[2])))
        for a in(*s0,*s1,*s2):fo.write(a.tobytes())
    ntot['v0']+=len(s0[0]);ntot['i0']+=len(s0[4])//3;ntot['v1']+=len(s1[0]);ntot['v2']+=len(s2[0])
    # datos
    r=pw.get((i,j));cj=np.zeros((0,5),np.float32)
    if r is not None:
        w=WA[r];g=w[(w[:,8]<.6)&(np.hypot(w[:,2]-w[:,0],w[:,3]-w[:,1])>.25)];d=g[:,2:4]-g[:,0:2];l=np.linalg.norm(d,axis=1);n=np.stack([d[:,1],-d[:,0]],1)/l[:,None];c=(g[:,:2]+g[:,2:4])/2-n*.2;cj=np.column_stack([c,l/2,np.full(len(l),.2),np.arctan2(d[:,1],d[:,0])])
    ar=AR[pa[i,j]] if (i,j) in pa else AR[:0];fa=FA[pf[i,j]] if (i,j) in pf else FA[:0];sp=SPA[ps[i,j]] if (i,j) in ps else SPA[:0]
    cj=np.vstack([cj]+([XJ[pxj[i,j]]] if (i,j) in pxj else [])+[np.column_stack([q[:,:2],np.full((len(q),2),r_),np.zeros(len(q))]) for q,r_ in((ar,.16),(fa,.10)) if len(q)])
    zz=lambda q:(alto(q[:,0],q[:,1])-ZB) if len(q) else np.zeros(0)
    s_=lambda q:sube(q[:,0],q[:,1]) if len(q) else np.zeros(0)
    AR3=np.column_stack([ar[:,:2],zz(ar)+s_(ar)-.04,ar[:,2]]);FA3=np.column_stack([fa[:,:2],zz(fa)+s_(fa),fa[:,2]]);SP3=np.column_stack([sp[:,:2],zz(sp),sp[:,2:]])
    ba=BA[pb[i,j]] if (i,j) in pb else BA[:0];mu=np.array(ZW.get((i,j),[])+MUP.get((i,j),[]),np.float32).reshape(-1,6);raw=struct.pack('<6i',len(cj),len(AR3),len(FA3),len(SP3),len(ba),len(mu))+b''.join(CAP(a).tobytes() for a in(cj,AR3,FA3,SP3,ba,mu))+ma
    z=zlib.compress(raw,9);IDX.append((i,j,len(dat),len(z),len(raw)));dat+=z
    ntot['caj']+=len(cj)
print(dict(ntot),'datos MB',len(dat)/1e6)
h=struct.pack('<i',len(IDX))+b''.join(struct.pack('<5i',*q) for q in IDX);open('/home/claude/game/assets/granada_datos.bin','wb').write(h+dat)
# relieve global
Zg=np.clip((Z-ZB+90)/500*65535,0,65535).astype(np.uint16)[::-1];z=zlib.compress(Zg.tobytes(),9);open('/home/claude/game/assets/granada_alturas.bin','wb').write(z);print('relieve',Zg.shape,len(Zg.tobytes()),len(z))
