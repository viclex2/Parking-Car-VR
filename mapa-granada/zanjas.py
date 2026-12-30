"""Relieve de 2 m con el perfil propio de cada calle, y pasos inferiores de verdad: la calle que va por debajo de otra
se corta del terreno y lleva sus rampas, sus muros y su techo (la malla la hace zanja_malla)."""
from base import *
import math,heapq
from collections import defaultdict
from scipy.ndimage import gaussian_filter,distance_transform_edt,map_coordinates
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix,diags
V,ED=pickle.load(open('vias.pkl','rb'));A2=np.load('mdt2.npy')
X0,Y0,E=-10200,-4500,4.0;NX,NY=3601,2251
def mdt(x,y,A=A2):return map_coordinates(A,[(np.atleast_1d(y).astype(float)+4600)/2-.5,(np.atleast_1d(x).astype(float)+10300)/2-.5],order=1,mode='nearest')
def al(F,x,y):return map_coordinates(F,[(np.asarray(y,float)-Y0)/E,(np.asarray(x,float)-X0)/E],order=1,mode='nearest')
co=lambda v:[P[n] for n in v['n']]
MAL=('service','living_street')
G=[LineString(co(v)) for v in V];T=shapely.STRtree(G)
# ---- grafo de todas las calles cada 3 m
nodo={};PT=[];HW=[];DE=[];AR=[];rutas={}
def nd(k,p,i):
    if k not in nodo:nodo[k]=len(PT);PT.append(p);HW.append(0.);DE.append([])
    a=nodo[k];HW[a]=max(HW[a],V[i]['hw']);DE[a].append(i);return a
for i,v in enumerate(V):
    if v['pue']:continue
    c=co(v);R=[nd(v['n'][0],c[0],i)]
    for a,p,b,q in zip(v['n'],c,v['n'][1:],c[1:]):
        l=math.dist(p,q);n=max(1,round(l/3))
        for k in range(1,n):R.append(nd((i,a,k),(p[0]+(q[0]-p[0])*k/n,p[1]+(q[1]-p[1])*k/n),i))
        R.append(nd(b,q,i))
    rutas[i]=R;AR+=[(a,b) for a,b in zip(R,R[1:]) if a!=b]
PT=np.array(PT);HW=np.array(HW);AR=np.array(AR);n=len(PT);LA=np.linalg.norm(PT[AR[:,0]]-PT[AR[:,1]],axis=1);print('nodos',n)
VEC=defaultdict(list)
# dirección de la calle en cada nodo
DI=np.zeros((n,2));
for (a,b),l in zip(AR,LA):
    u=(PT[b]-PT[a])/max(l,1e-3);
    for k in(a,b):DI[k]+=u if DI[k]@u>=0 else -u
DI/=np.linalg.norm(DI,axis=1,keepdims=True)+1e-9;NO=np.column_stack([DI[:,1],-DI[:,0]])
zc=np.median(np.stack([mdt(*(PT+NO*(o*np.minimum(1.6,HW*.6))[:,None]).T) for o in(-1,0,1)]),0)
# ---- túneles y calles de arriba
tun=[i for i,v in enumerate(V) if v['tun'] and v['h'] not in MAL]
tubo=np.zeros(n,bool);st=np.zeros(n,bool)
for i,v in enumerate(V):
    if v['tun'] and i in rutas:tubo[rutas[i]]=True
boca=np.zeros(n,bool)
for i in range(len(V)):
    if i in rutas and not V[i]['tun']:boca[rutas[i]]=True
oculto=tubo&~boca                                 # nudos que sólo están en túnel
def suaviza(z,val,vueltas,W=1.):
    """media con los vecinos de la calle; los nudos no válidos se rellenan"""
    w=1/np.maximum(LA,.5);w[~(val[AR[:,0]]|val[AR[:,1]])]*=1
    M=coo_matrix((np.r_[w,w],(np.r_[AR[:,0],AR[:,1]],np.r_[AR[:,1],AR[:,0]])),shape=(n,n)).tocsr();s=np.asarray(M.sum(1)).ravel()+1e-9
    for _ in range(vueltas):z=np.where(val,z*.5+.5*(M@z)/s,(M@z)/s)
    return z
# dentro de un túnel, línea recta entre bocas
def interior(z,dentro_,vu=0):
    from scipy.sparse.linalg import spsolve
    I=np.flatnonzero(dentro_);ix=np.full(n,-1);ix[I]=np.arange(len(I));w=1/np.maximum(LA,.3);r,c,d,B=[],[],[],np.zeros(len(I));S=np.zeros(len(I))
    for (a,b),k in zip(AR,w):
        for p,q in((a,b),(b,a)):
            if ix[p]>=0:
                S[ix[p]]+=k
                if ix[q]>=0:r.append(ix[p]);c.append(ix[q]);d.append(-k)
                else:B[ix[p]]+=k*z[q]
    S+=1e-9;z=z.copy();z[I]=spsolve((coo_matrix((d,(r,c)),shape=(len(I),)*2)+diags(S)).tocsc(),B);return z
# lo que el modelo no ve: la calle de abajo bajo la de arriba, y la de arriba donde el puente se quitó
def dist(src,mx,ok=None):
    if not VEC:
        for (a,b),l in zip(AR,LA):VEC[a].append((b,l));VEC[b].append((a,l))
    d={int(s):0. for s in src};h=[(0.,int(s)) for s in src];heapq.heapify(h)
    while h:
        x,a=heapq.heappop(h)
        if x>d.get(a,1e9):continue
        for b,l in VEC[a]:
            if (ok is None or ok[b]) and x+l<min(mx,d.get(b,1e9)):d[b]=x+l;heapq.heappush(h,(x+l,b))
    return d
malo=np.zeros(n,bool);CRU=[]                    # (vía de abajo, vía de arriba)
for i in tun:
    for j in T.query(G[i],predicate='crosses'):
        if not V[j]['tun'] and not set(V[i]['n'])&set(V[j]['n']):CRU.append((i,int(j)))
for i,v in enumerate(V):
    if v['pue']:
        for j in T.query(G[i],predicate='crosses'):
            if not V[j]['pue'] and not V[j]['tun'] and not set((v['n'][0],v['n'][-1]))&set(V[j]['n']):CRU.append((int(j),i))
for i in tun:malo[[k for k in rutas[i] if oculto[k]]]=True
deb=set();enc=set()
for i,j in CRU:
    U_=G[j].buffer(V[j]['hw']+4.2,cap_style=2);D_=G[i].buffer(V[i]['hw']+3.5,cap_style=2);x=G[i].intersection(G[j]);x=x if x.geom_type=='Point' else x.geoms[0]
    R=np.array(rutas[i]);c=[int(R[np.argmin(np.linalg.norm(PT[R]-(x.x,x.y),axis=1))])]
    for k in dist(c,45.):
        if shapely.contains_xy(U_,*PT[k]) and not(j in DE[k]):malo[k]=True;deb.add(k)
    deb.add(c[0])
    if j in rutas:
        R=np.array(rutas[j]);c=[int(R[np.argmin(np.linalg.norm(PT[R]-(x.x,x.y),axis=1))])]
        for k in dist(c,45.):
            if shapely.contains_xy(D_,*PT[k]) and not(i in DE[k]):malo[k]=True;enc.add(k)
for i in tun:
    R=rutas[i]
    for k in dist([R[0],R[-1]],4.5):
        if not any(V[q]['rot'] for q in DE[k]) and k not in enc:malo[k]=True
print('cruces a distinto nivel',len(CRU),'nudos tapados',malo.sum())
z1=interior(zc,malo|oculto)
z1=suaviza(z1,np.ones(n,bool),7)
rap=np.zeros(n,bool)                              # en las vías rápidas el modelo trae las barreras: se alisa más
for i,v in enumerate(V):
    if i in rutas and v['h'].split('_')[0] in('motorway','trunk'):rap[rutas[i]]=True
for corte in(.35,.2):
    zs=suaviza(z1,np.ones(n,bool),60);raro=rap&(np.abs(z1-zs)>corte);z1=np.where(raro,zs,z1)
z1=np.where(rap,suaviza(z1,np.ones(n,bool),25),z1)
# pendiente propia en cada nodo
def pend_(z):
    s=np.zeros(n);w=np.zeros(n)
    for a,b in((AR[:,0],AR[:,1]),(AR[:,1],AR[:,0])):
        d=PT[b]-PT[a];t=(d*DI[a]).sum(1);np.add.at(s,a,(z[b]-z[a])*t);np.add.at(w,a,t*t)
    return np.clip(s/np.maximum(w,.5),-.3,.3)
def puente_z(i,x):
    v=V[i];g=G[i];ka,kb=nodo.get(v['n'][0]),nodo.get(v['n'][-1]);za=z1[ka] if ka is not None else mdt(*g.coords[0])[0];zb=z1[kb] if kb is not None else mdt(*g.coords[-1])[0];s=g.project(Point(x))/g.length;return za*(1-s)+zb*s
# ---- hueco mínimo: si no cabe, la de abajo baja un poco más
lim=np.full(n,1e9)
for i,j in CRU:
    U_=G[j].buffer(V[j]['hw']+1.,cap_style=2)
    for k in rutas[i]:
        if shapely.contains_xy(U_,*PT[k]):
            if V[j]['pue']:z=puente_z(j,PT[k])
            else:R=np.array(rutas[j]);z=z1[R[np.argmin(np.linalg.norm(PT[R]-PT[k],axis=1))]]
            lim[k]=min(lim[k],z-5.0)
for i in tun:                                      # túnel con poca tierra encima: también baja
    R=np.array(rutas[i]);h=mdt(*PT[R].T)-z1[R]
    if len(R)>12 and .8<np.median(h)<4.7 and not V[i]['rot'] and not any(a==i and V[b]['h']=='motorway' for a,b in CRU):print('baja entero',V[i]['h'],V[i]['nom'],np.round(PT[R[0]]));lim[R[4:-4]]=np.minimum(lim[R[4:-4]],mdt(*PT[R[4:-4]].T)-5.)
alta={k for i,j in CRU if j in rutas for k in rutas[j] if k in enc}
dist([0],1.)
def cono(z,lim,pen):
    z=np.minimum(z,lim);h=[(z[a],int(a)) for a in np.flatnonzero(lim<1e8)];heapq.heapify(h)
    while h:
        x,a=heapq.heappop(h)
        if x>z[a]+1e-9:continue
        for b,l in VEC[a]:
            y=x+l*pen
            if y<z[b]-1e-4 and b not in alta:z[b]=y;heapq.heappush(h,(y,b))
    return z
z2=cono(z1.copy(),lim,.075);b_=z2<z1-.05;print('rebajados por falta de hueco',b_.sum(),'máx',(z1-z2).max());z2=np.where(b_,np.minimum(z2,suaviza(z2,np.ones(n,bool),4)),z2)
# ---- garajes con su rampa hundida
kp=cKDTree(PT)
def lados(k,z,o):
    """cuánto sube el terreno a cada lado"""
    p=PT[k];h=HW[k][:,None];return np.stack([mdt(*(p+NO[k]*(h+o)*s).T)-z[k] for s in(1,-1)],1)
gar=[]
for i,v in enumerate(V):
    if v['tun'] and v['h'] in MAL and G[i].length>7:
        R=rutas[i];ex=[k for k in(R[0],R[-1]) if boca[k]]
        if ex and max(lados(np.array([k]),z2,2.6).max() for k in ex)>2.6:gar.append(i)
print('garajes con rampa',len(gar))
for i in gar:
    R=rutas[i];ex=[k for k in(R[0],R[-1]) if boca[k]]
    if len(ex)==1:                                 # sin salida: sólo la boca, con su puerta
        z2[[k for k in R]]=z2[ex[0]];R=R if R[0]==ex[0] else R[::-1];rutas[i]=R[:min(len(R),4)]
abajo=tun+gar;bj=np.zeros(n,bool)
for i in abajo:bj[rutas[i]]=True
bj&=oculto|bj
# ---- qué trozos llevan muros
sem_={k for i in abajo for k in rutas[i]}|{k for k in deb}
d=dist(sem_,340.);k=np.array(sorted(d));rotos=np.array([any(V[q]['rot'] for q in DE[a]) for a in k]);S2=lados(k,z2,2.8).max(1);S1=lados(k,z2,1.0).max(1)
rebaj=(z1-z2)[k]>.25
fuerte=((S2>1.5)|rebaj&(S2>.6));flojo=(S2>.45)|rebaj
enT=np.zeros(n,bool);enT[k[fuerte&~oculto[k]]]=True;fl=np.zeros(n,bool);fl[k[flojo]]=True
q=list(np.flatnonzero(enT))
while q:
    a=q.pop()
    for b,l in VEC[a]:
        if not enT[b] and fl[b] and b not in alta and not(oculto[b] and not bj[b]):enT[b]=True;q.append(b)
for a in alta:enT[a]=False
ciego=np.array([oculto[a] and not bj[a] for a in range(n)]);enT[ciego]=False
for i in abajo:
    for a in rutas[i]:
        if a not in alta or oculto[a]:enT[a]=True
U_a=shapely.union_all([G[j].buffer(V[j]['hw']+1.5,cap_style=2) for j in {j for i,j in CRU if not V[j]['pue']}]);shapely.prepare(U_a)
sem2=[a for a in np.flatnonzero(enT) if bj[a] or (a in deb and U_a.contains(Point(PT[a])))]
for a in dist(sem2,13.5):
    if a not in alta and not ciego[a] and not oculto[a]:enT[a]=True
# grupos sueltos muy cortos fuera
E_=[(a,b) for a,b in AR if enT[a] and enT[b] and not((a in alta) and (b in alta))]
import networkx as nx
Gx=nx.Graph(E_)
for c in list(nx.connected_components(Gx)):
    L=sum(math.dist(PT[a],PT[b]) for a,b in Gx.subgraph(c).edges);tb=any(bj[a] for a in c)
    if L<40 and not tb or not(tb or any(a in deb for a in c)):
        for a in c:enT[a]=False
E_=[(int(a),int(b)) for a,b in E_ if enT[a] and enT[b]];VT=[set(DE[a])&set(DE[b]) for a,b in E_]
# un tramo es de una vía concreta (las que se cruzan a otro nivel no entran)
sirve=lambda s:sorted(s,key=lambda i:i not in abajo)
TR=[(a,b,sirve(s)[0]) for (a,b),s in zip(E_,VT) if sirve(s)]
print('tramos en zanja',len(TR),'metros',round(sum(math.dist(PT[a],PT[b]) for a,b,_ in TR)))
MG=.5
seg=[(PT[a],PT[b],z2[a],z2[b],V[i]['hw'],i) for a,b,i in TR];pol=[LineString([p,q]).buffer(h+MG,quad_segs=4) for p,q,_,_,h,_ in seg]
pol=[LineString([p,q]).buffer(h+MG,cap_style=2,join_style=2) for p,q,_,_,h,_ in seg];gr_=Counter=None
from collections import Counter
g_=Counter([a for a,b,_ in TR]+[b for a,b,_ in TR]);pol+=[Point(PT[a]).buffer(max(HW_ for HW_ in [HW[a]]) +MG,quad_segs=6) for a,c in g_.items() if c>=2]
TOD=shapely.union_all(pol,grid_size=.02).buffer(2.3,join_style=2).buffer(-2.3,join_style=2)
arr=[]
for i,j in CRU:
    if V[j]['pue']:continue
    x=G[i].intersection(G[j])
    for p in getattr(x,'geoms',[x]):arr.append(G[j].buffer(V[j]['hw']+1.5,cap_style=2).intersection(p.centroid.buffer(V[i]['hw']+V[j]['hw']+9)))
CUB=shapely.union_all([LineString(PT[rutas[i]]).buffer(V[i]['hw']+MG+.6,cap_style=2) for i in abajo]+[a for a in arr]).intersection(TOD);CUB=CUB.buffer(.02)
ABI=TOD.difference(CUB);ABI=shapely.union_all([g for g in getattr(ABI,'geoms',[ABI]) if g.buffer(-.4).area>10]);CUB=TOD.difference(ABI)
CUB=shapely.union_all([g.intersection(TOD) for q in getattr(CUB,'geoms',[CUB]) for g in [q.buffer(-1.1,join_style=2).buffer(1.1,join_style=2)] if g.area>6]);CUB=CUB.buffer(.8,join_style=2).buffer(-.8,join_style=2).intersection(TOD);ABI=TOD.difference(CUB)
print('abierto m2',round(ABI.area),'tapado',round(CUB.area))
# ---- relieve de fuera
YY,XX=np.mgrid[0:NY,0:NX];XX=XX*E+X0;YY=YY*E+Y0
im=Image=None
from PIL import Image,ImageDraw
im=Image.new('L',(A2.shape[1],A2.shape[0]),0);D=ImageDraw.Draw(im)
for g in getattr(TOD,'geoms',[TOD]):
    g=g.buffer(3.4);D.polygon([((x+10300)/2-.5,(y+4600)/2-.5) for x,y in g.exterior.coords],fill=1)
    for r in g.interiors:D.polygon([((x+10300)/2-.5,(y+4600)/2-.5) for x,y in r.coords],fill=0)
m=np.array(im)>0;_,(a,b)=distance_transform_edt(m,return_indices=True);B2=A2[a,b];w=gaussian_filter(m.astype(np.float32),2.);B2=np.where(m,gaussian_filter(B2,3.),B2);base=mdt(XX.ravel(),YY.ravel(),gaussian_filter(B2,.8)).reshape(NY,NX)
de_=distance_transform_edt(~shapely.contains_xy(TOD.buffer(1.2),XX,YY).reshape(NY,NX))*E;dn=de_<=.1;_,(a,b)=distance_transform_edt(dn,return_indices=True);b3=np.where(dn,base[a,b],base);g1_=gaussian_filter(b3,2.6);k=np.clip((de_-3)/12,0,1);base=(g1_*(1-k)+b3*k).astype(np.float32)      # junto a los muros, liso
vale=~(oculto|enT)
for a in alta:vale[a]=True
# las calles de encima de un túnel sí mandan
I=np.flatnonzero(vale);sl=pend_(z2)[I];eP,eH,eD,eZ,eS=[],[],[],[],[]
# estribos: el terreno llega a la altura del tablero hasta unos metros dentro del puente
for i,v in enumerate(V):
    if not v['pue']:continue
    g=G[i];L=g.length;za,zb=puente_z(i,g.coords[0]),puente_z(i,g.coords[-1]);S_=sorted(g.project(G[b].intersection(g).centroid) for a,b in [(q,w) for w,q in CRU if q==i])
    for pta in(0,1):
        if (v['n'][0] if pta==0 else v['n'][-1]) not in nodo:continue
        lib=min([(s if pta==0 else L-s) for s in S_],default=L);lo=[w for w,q in CRU if q==i];lib-=max([V[w]['hw'] for w in lo],default=0)+1.8
        for d_ in(1.5,4.,6.5):
            if d_>min(lib,L*.45):break
            s_=d_ if pta==0 else L-d_;p=np.array(g.interpolate(s_).coords[0]);q=np.array(g.interpolate(min(L,s_+1)).coords[0])-np.array(g.interpolate(max(0,s_-1)).coords[0]);q/=np.linalg.norm(q)+1e-9;
            if d_>lib-2.2 and d_>1.6:break
            for lo_ in np.linspace(-1,1,max(2,round(v['hw']/1.6)))*max(0,v['hw']-1.2):eP.append(p+np.array([q[1],-q[0]])*lo_);eH.append(1.3);eD.append(q);eZ.append(za+(zb-za)*s_/L);eS.append((zb-za)/L)
PT_=np.vstack([PT[I],np.array(eP)]);HW_a=np.r_[HW[I],eH];DI_=np.vstack([DI[I],np.array(eD)]);z2_=np.r_[z2[I],eZ];sl=np.r_[sl,eS];I=np.arange(len(PT_));K=cKDTree(PT_);print('puntos de estribo',len(eP))
C=np.column_stack([XX.ravel(),YY.ravel()]);F=base.ravel().copy()
for t in np.array_split(np.arange(len(C)),40):
    dd,ii=K.query(C[t],k=8,distance_upper_bound=22.);ok=ii<len(I);ii=np.where(ok,ii,0);de=np.where(ok,np.maximum(0,dd-HW_a[ii]),1e3);zz=z2_[ii]+((C[t][:,None]-PT_[ii])*DI_[ii]).sum(2)*sl[ii]
    w=1/(.6+de)**4*np.exp(-(dd/9.)**2)+1e-12;z=(zz*w).sum(1)/w.sum(1);k_=np.clip((de.min(1)-3.1)/6.5,0,1);k_=k_*k_*(3-2*k_);F[t]=z*(1-k_)+F[t]*k_
F=F.reshape(NY,NX).astype(np.float32)
# el terreno sobre lo tapado deja sitio al techo
seg_=shapely.STRtree([LineString([s[0],s[1]]) for s in seg])
def zt(x,y):
    p=shapely.points(np.atleast_1d(x),np.atleast_1d(y));i=seg_.nearest(p);r=np.empty(len(p))
    A_=np.array([s[0] for s in seg])[i];B_=np.array([s[1] for s in seg])[i];q=np.column_stack([np.atleast_1d(x),np.atleast_1d(y)]);d=B_-A_;t=np.clip(((q-A_)*d).sum(1)/np.maximum((d*d).sum(1),1e-6),0,1);return np.array([s[2] for s in seg])[i]*(1-t)+np.array([s[3] for s in seg])[i]*t
c=shapely.contains_xy(CUB.buffer(2.),XX,YY);f=zt(XX[c],YY[c]);GA=shapely.union_all([LineString([PT[a],PT[b]]).buffer(HW[a]+3) for i in gar for a,b in zip(rutas[i],rutas[i][1:])]);esg=shapely.contains_xy(GA,XX[c],YY[c])
for i in tun:
    R=[k for k in rutas[i]];h=al(F,*PT[R].T)-z2[R];
    if h.min()<4.6:print('justo',V[i]['h'],V[i]['nom'][:20],np.round(PT[R[len(R)//2]]),np.round(h[::max(1,len(h)//8)],1))
_d1,_i1=K.query(C,distance_upper_bound=14.);_ok=_i1<len(PT_);_i1=np.where(_ok,_i1,0);_enc=_ok&(_d1<HW_a[_i1]+1.5)      # celdas que son de una calle: no se levantan
F[c]=np.where(_enc.reshape(NY,NX)[c],F[c],np.maximum(F[c],f+np.where(esg,2.95,5.3)));print('techo: hueco sobre lo tapado',np.percentile(F[c]-f,[1,5,25,50]))
# donde la rampa llega arriba, el terreno acaba a la misma altura que ella
ext=[(k,) for k,c in g_.items() if c==1 and not oculto[k]];XE=[PT[k[0]] for k in ext];ZE=[z2[k[0]] for k in ext];HE=[HW[k[0]] for k in ext]
# las calles que desembocan en la hundida: por ahí no hay muro y el terreno llega a su altura
IDT={i for *_,i in TR};NT={k for a,b,_ in TR for k in(a,b)};BT=TOD.boundary;nd_=0
for i in range(len(V)):
    if i in IDT or i not in rutas or V[i]['tun'] or not BT.intersects(G[i]) or not any(k in NT for k in rutas[i]):continue
    R=rutas[i];x=BT.intersection(G[i]);s=np.array([G[i].project(Point(PT[k])) for k in R]);
    for p in getattr(x,'geoms',[x]):
        p=p.centroid;q=G[i].project(p);z_=float(np.interp(q,s,z2[R])) if s[-1]>s[0] else z2[R[0]]
        if abs(z_-float(np.interp(0,[0],[z2[R[int(np.argmin(abs(s-q)))]]])))<9:XE.append(np.array([p.x,p.y]));ZE.append(z_);HE.append(V[i]['hw']);nd_+=1
print('desembocaduras',nd_);XE=np.array(XE);ZE=np.array(ZE)
CXY=cKDTree(C)
for vuelta in range(4):
    dl=ZE-al(F,XE[:,0],XE[:,1]);
    if vuelta==0:
        for q in np.argsort(-abs(dl))[:14]:print('  remate',np.round(XE[q]),round(float(dl[q]),1))
    if vuelta==0:print('remates',len(XE),'desnivel',np.percentile(np.abs(dl),[50,90,100]))
    num_=np.zeros(F.size);den=np.zeros(F.size)
    for q,p in enumerate(XE):
        i=np.array(CXY.query_ball_point(p,20.));w=np.exp(-(np.linalg.norm(C[i]-p,axis=1)/8.)**2);w=np.where(_enc[i]&(np.linalg.norm(PT_[_i1[i]]-p,axis=1)>9.),0,w);num_[i]+=w*w*dl[q];den[i]+=w
    F=(F.ravel()+np.where(den>0,num_/np.maximum(den,1e-6),0)).reshape(NY,NX).astype(np.float32)
print('  tras corregir',np.percentile(np.abs(ZE-al(F,XE[:,0],XE[:,1])),[50,90,100]))
FIN=list(zip(XE,HE))
np.save('relieve.npy',F);np.save('relieve0.npy',F)
pickle.dump({k:float(z2[a]) for k,a in nodo.items() if not isinstance(k,tuple)},open('nudos_z.pkl','wb'))
Z_=dict(fin=FIN,seg=seg,TOD=TOD,ABI=ABI,CUB=CUB,ids={i for *_,i in TR},abajo=set(abajo),gar=set(gar))
pickle.dump(Z_,open('zanjas.pkl','wb'))
# la calle que pasa bajo un puente queda siempre despejada
kb=[k for i,j in CRU if V[j]['pue'] and i in rutas for k in rutas[i] if not enT[k] and not oculto[k] and G[j].distance(Point(PT[k]))<V[j]['hw']+26]
kb=np.array(sorted(set(kb)));kt=cKDTree(PT[kb]);dd,ii=kt.query(C,k=3,distance_upper_bound=15.);ok=ii<len(kb);ii=np.where(ok,ii,0);tp=np.where(ok,z2[kb][ii]+np.maximum(0,dd-HW[kb][ii]-2.6)*1.1,1e9).min(1);print('despejado bajo puentes',(F.ravel()>tp+.05).sum());F=np.minimum(F,tp.reshape(NY,NX)).astype(np.float32);np.save('relieve.npy',F);np.save('relieve0.npy',F)
# calles pegadas a otra mucho más baja: la rejilla no llega, así que llevan su losa
LOS=[]
for i,v in enumerate(V):
    if v['pue'] or v['tun'] or i not in rutas or v['hw']<1.6 or v['h'].split('_')[0] not in('motorway','trunk','primary','secondary','tertiary'):continue
    R=np.array(rutas[i]);
    if len(R)<3:continue
    e_=(HW[R]*.9)[:,None];q1,q2=PT[R]+NO[R]*e_,PT[R]-NO[R]*e_;m_=np.maximum(np.abs(al(F,*q1.T)-z2[R]),np.abs(al(F,*q2.T)-z2[R]))>.22;m_&=~enT[R]
    if not m_.any():continue
    m_=m_|np.r_[m_[1:],False]|np.r_[False,m_[:-1]];m_=m_|np.r_[m_[1:],False]|np.r_[False,m_[:-1]];m_&=~enT[R];a=0
    while a<len(R):
        if not m_[a]:a+=1;continue
        b=a
        while b+1<len(R) and m_[b+1]:b+=1
        if b-a>=2:LOS.append({'p':PT[R[a:b+1]],'z':z2[R[a:b+1]]+.015,'hw':v['hw'],'h':v['h'],'n':(-1,-1),'id':v['id'],'losa':True})
        a=b+1
print('losas',len(LOS),'metros',round(sum(np.linalg.norm(np.diff(q['p'],axis=0),axis=1).sum() for q in LOS)));pickle.dump(LOS,open('losas.pkl','wb'))
# puentes: altura en los dos extremos según la calle a la que llegan
pickle.dump({v['id']:(puente_z(i,G[i].coords[0]),puente_z(i,G[i].coords[-1])) for i,v in enumerate(V) if v['pue']},open('puente_z.pkl','wb'))
pn=np.abs(pend_(z2));print('pendientes de calle',np.percentile(pn,[50,90,99,99.9]))
