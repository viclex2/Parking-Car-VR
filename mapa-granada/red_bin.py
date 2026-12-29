from edif_h import *
import struct,zlib
from scipy.spatial import cKDTree
D,SEM,U,TR,gr,radio=pickle.load(open('carriles.pkl','rb'));A,X=pickle.load(open('aceras.pkl','rb'));PU=pickle.load(open('puentes.pkl','rb'));ZB=650.
TI={'via':0,'cruce':1,'entrada':2,'anillo':3,'salida':4};GI={'recto':0,'izq':1,'der':2}
TAB=[(LineString(q['p']),q) for q in PU];TT=shapely.STRtree([a for a,_ in TAB])
K=cKDTree([x['c'] for x in X]);me=[];pts=[];zs=[];si=[];co=[];pz=[];v=[];nz=0
for c in D:
    p=np.asarray(c['p']);g=LineString(p);w=c.get('w') if c['t']=='via' else None;z0=-1
    ids=set()
    if w:
        for a in {U[k]['id'] for k in TR[c['tr']]['w']}:ids.add(a)
    h=alto(p[:,0],p[:,1]);hz=h.copy();en=False
    for k in TT.query(g,predicate='dwithin',distance=.5):
        l,q=TAB[k]
        if c['t']=='via' and not any(U[a]['pue'] for a in TR[c['tr']]['w']):continue
        for i,r in enumerate(p):
            if l.distance(Point(r))<q['hw']+.3:
                s=l.project(Point(r))/l.length*(len(q['z'])-1);j=min(int(s),len(q['z'])-2);zz=q['z'][j]*(1-(s-j))+q['z'][j+1]*(s-j)
                if zz>hz[i]:hz[i]=zz;en=en or zz-h[i]>.25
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
    for a,b,z,y in zip(q['p'],q['p'][1:],q['z'],q['z'][1:]):T.append([a[0],-a[1],b[0],-b[1],z-ZB,y-ZB,q['hw']+.2])
B.append(f(T,np.float32));raw=struct.pack('<i',len(B))+b''.join(struct.pack('<i',len(b)) for b in B)+b''.join(B);z=zlib.compress(raw,9);open('/home/claude/game/assets/granada_red.bin','wb').write(struct.pack('<i',len(raw))+z);print('MB',len(raw)/1e6,len(z)/1e6)
