from edif_h import *
import struct,zlib
from scipy.spatial import cKDTree
from zanja_h import ZJ,zt,TOD,ABI,CUB,SG
D,SEM,U,TR,gr,radio=pickle.load(open('carriles.pkl','rb'));A,X=pickle.load(open('aceras.pkl','rb'));PU=pickle.load(open('puentes.pkl','rb'));ZB=650.
TI={'via':0,'cruce':1,'entrada':2,'anillo':3,'salida':4};GI={'recto':0,'izq':1,'der':2}
TAB=[(LineString(q['p']),q) for q in PU];TT=shapely.STRtree([a for a,_ in TAB])
_V,_=pickle.load(open('vias.pkl','rb'));IDS={_V[i]['id'] for i in ZJ['ids']};LOI={q['id'] for q in PU if q.get('losa')};del _V
K=cKDTree([x['c'] for x in X]);me=[];pts=[];zs=[];si=[];co=[];pz=[];v=[];nz=0
for c in D:
    p=np.asarray(c['p']);g=LineString(p);w=c.get('w') if c['t']=='via' else None;z0=-1
    ids=set()
    if w:
        for a in {U[k]['id'] for k in TR[c['tr']]['w']}:ids.add(a)
    h=alto(p[:,0],p[:,1]);via=c['t']=='via';ws=[U[k] for k in TR[c['tr']]['w']] if via else [];su_=bool({q['id'] for q in ws}&IDS);pu_=any(q['pue'] or q['id'] in LOI for q in ws)
    # a qué altura va cada punto: terreno, tablero o calle hundida; se elige el camino que no da saltos
    cand=[[] for _ in p];abi=shapely.contains_xy(ABI,p[:,0],p[:,1]);tod=shapely.contains_xy(TOD,p[:,0],p[:,1])
    for i in np.flatnonzero(~abi):cand[i].append((h[i],0.))
    if tod.any() or abi.any():
        z_=zt(p[:,0],p[:,1])
        for i in np.flatnonzero(tod|abi):cand[i].append((z_[i],0. if su_ or not via else 1.5))
    for k in TT.query(g,predicate='dwithin',distance=9.):
        l,q=TAB[k];s_=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q['p'],axis=0),axis=1))]
        for i,r in enumerate(p):
            d_=l.distance(Point(r));t=l.project(Point(r))
            if d_<q['hw']+.3 and .02<t<l.length-.02:cand[i].append((float(np.interp(t,s_,q['z'])),0. if pu_ or not via else 1.5))
    amb=any(len(k)!=1 for k in cand) or abi.any();hz=h.copy();en=False
    if amb:
        for i,k in enumerate(cand):
            if not k:cand[i]=[(h[i],0.)]
        C_=[np.array([a_[1] for a_ in cand[0]])];B_=[]
        for i in range(1,len(p)):
            z0_=np.array([a_[0] for a_ in cand[i-1]]);z1_=np.array([a_[0] for a_ in cand[i]]);m_=np.abs(z1_[:,None]-z0_[None])**1.5+C_[-1][None];B_.append(m_.argmin(1));C_.append(m_.min(1)+np.array([a_[1] for a_ in cand[i]]))
        j=int(np.argmin(C_[-1]+(np.array([-.01*a_[0] for a_ in cand[-1]]))));hz[-1]=cand[-1][j][0]
        for i in range(len(p)-2,-1,-1):j=int(B_[i][j]);hz[i]=cand[i][j][0]
        en=bool((np.abs(hz-h)>.04).any())
    if en:z0=nz;zs.append(hz-ZB);nz+=len(p)
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))];np0=sum(0 for _ in ())
    pp=[]
    if en is False:
        for k in set(sum(K.query_ball_point(p,5.),[])):
            x=X[k];r=Point(x['c']);dd=g.distance(r);u=p[-1]-p[0];u=u/(np.linalg.norm(u)+1e-9)
            # el paso cruza de lado a lado: vale si el carril lo corta
            a=np.array(x['c'])-x['d']*9;b=np.array(x['c'])+x['d']*9;I=g.intersection(LineString([a,b]))
            if not I.is_empty and I.geom_type=='Point' and I.distance(r)<8.5 and abs(u@x['d'])<.8:pp.append((g.project(I),k))
    con=c.get('conf') or c.get('cede') or []
    me.append([TI[c['t']],len(pts) and me[-1][1]+me[-1][2],len(p),len(si),len(c['sig']),len(co),len(con),c.get('de',-1),GI.get(c.get('g'),-1),c.get('prio',1),c['sem'][0] if c.get('sem') else -1,c.get('fase',0),z0,len(pz),len(pp)]);pts.append(p);si+=c['sig'];co+=con;pz+=pp;v.append(c['v'])
P_=np.concatenate(pts);print('puntos',len(P_),'con altura propia',nz,'pasos en carril',len(pz))
# vueltas de acera sin puntos de más
R=[];RM=[];n=0;S=[]
for a in A:
    b=np.vstack([a,a[:1]]);l=LineString(b);q=np.array(l.simplify(.15).coords)[:-1];s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(b,axis=0),axis=1))];S.append((s,LineString(np.vstack([q,q[:1]]))));RM.append([n,len(q)]);R.append(q);n+=len(q)
XX=[]
for x in X:
    m=[]
    for k in('a','b'):i,j=x[k];m+=[i,S[i][1].project(Point(A[i][j]))]
    XX.append([*x['c'],*x['d'],*m,*(x['sem'] if x['sem'] else (-1,0,0))])
print('puntos de acera',n)
f=lambda a,t:np.asarray(a,t).tobytes();B=[f(me,np.int32),f(np.stack([P_[:,0],-P_[:,1]],1),np.float32),f(np.concatenate(zs) if zs else [],np.float32),f(si,np.int32),f(co,np.int32),f(pz,np.float32),f(v,np.float32),f(RM,np.int32),f(np.concatenate(R)*[1,-1],np.float32),f(XX,np.float32),f([[s[0],s[1],s[2],s[3],s[4],float(alto(s[0],s[1]))-ZB] for s in SEM],np.float32)]
# tableros: a, b, za, zb, medio ancho
T=[]
for q in PU:
    for a,b,z,y in zip(q['p'],q['p'][1:],q['z'],q['z'][1:]):T.append([a[0],-a[1],b[0],-b[1],z-ZB,y-ZB,q['hw']+.2,0])
for a,b,z,y,h,_ in SG:T.append([a[0],-a[1],b[0],-b[1],z-ZB,y-ZB,h+.5,2 if CUB.intersects(LineString([a,b])) else 1])
B.append(f(T,np.float32));raw=struct.pack('<i',len(B))+b''.join(struct.pack('<i',len(b)) for b in B)+b''.join(B);z=zlib.compress(raw,9);open('/home/claude/game/assets/granada_red.bin','wb').write(struct.pack('<i',len(raw))+z);print('MB',len(raw)/1e6,len(z)/1e6)
