"""Pintura de la calzada, puentes, árboles, farolas, bancos y pasos de cebra."""
from edif_h import *
from scipy.spatial import cKDTree
V,ED=pickle.load(open('vias.pkl','rb'));D,SEM,U,TR,gr,radio=pickle.load(open('carriles.pkl','rb'));SP,ZON,BAN=pickle.load(open('plazas.pkl','rb'));URB=pickle.load(open('urb.pkl','rb'));shapely.prepare(URB)
LV=[LineString([P[k] for k in v['n']]) for v in V];sup=[i for i,v in enumerate(V) if not v['tun'] and not v['pue']];BV=[LV[i].buffer(V[i]['hw'],cap_style=2) for i in sup];TB=shapely.STRtree(BV);TL=shapely.STRtree([LV[i] for i in sup]);TE=shapely.STRtree(ED)
Q=[]                                           # cuadros: 4 esquinas + color (0 blanco,1 amarillo,2 azul)
def linea_p(a,b,w,c=0):
    a=np.asarray(a,float);b=np.asarray(b,float);l=np.linalg.norm(b-a)
    if l<.05:return
    d=(b-a)/l;n=np.array([d[1],-d[0]])*w/2;Q.append((*(a+n),*(b+n),*(b-n),*(a-n),c))
# ---- pasos de cebra: los cruces peatonales reales
CR=[];ctr=[]
for i,(ns,t) in W.items():
    if t.get('footway')!='crossing' and t.get('crossing') is None or t.get('highway') not in('footway','cycleway','path','pedestrian') or t.get('crossing')=='unmarked':continue
    l=linea(ns)
    if len(l)<2:continue
    g=LineString(l)
    if g.length>45:continue
    for k in TB.query(g,predicate='intersects'):
        x=g.intersection(BV[k])
        if x.is_empty or x.length<2.2 or x.geom_type!='LineString':continue
        v=V[sup[k]]
        if v['h']=='service' or v['h'].startswith('motorway'):continue
        a,b=np.array(x.coords[0]),np.array(x.coords[-1]);u=(b-a)/np.linalg.norm(b-a);m=(a+b)/2
        if any(math.dist(m,q)<2.5 for q in ctr[-40:]):continue
        eje=LV[sup[k]];s=eje.project(Point(m));e=np.array(eje.interpolate(min(s+1,eje.length)).coords[0])-np.array(eje.interpolate(max(0,s-1)).coords[0]);e/=np.linalg.norm(e)+1e-9
        if abs(u@e)>.72:continue
        ctr.append(m);n=int((np.linalg.norm(b-a)-.3)//1.0)
        for j in range(n):
            c=a+u*(.55+j*1.0+(np.linalg.norm(b-a)-.3-n)/2);linea_p(c-e*1.9,c+e*1.9,.5)
        CR.append((m,u,e,np.linalg.norm(b-a),sup[k],a,b))
print('pasos',len(CR),'cuadros',len(Q));TCR=cKDTree([c[0] for c in CR])
# ---- líneas de carril
def en_cruce(p):
    return False
RG={r:(np.array([P[k] for k in g]),radio[r]) for r,g in gr.items()};ck=[(p,r) for g,r in RG.values() for p in g];TC=cKDTree([c[0] for c in ck]);RR=np.array([c[1] for c in ck])
n0=len(Q)
def guion(g,o,on,off,w,c=0):
    L=np.array(g.coords);s=0;tot=g.length
    def pt(s):
        a=np.array(g.interpolate(s).coords[0]);b=np.array(g.interpolate(min(s+1,tot)).coords[0])-np.array(g.interpolate(max(0,s-1)).coords[0]);b/=np.linalg.norm(b)+1e-9;return a+np.array([b[1],-b[0]])*o
    while s+on<=tot:
        a,b=pt(s),pt(s+on);m=(a+b)/2;d,i=TC.query(m)
        if d>RR[i]+1.5:
            dd,_=TCR.query(m)
            if dd>4.5:linea_p(a,b,w,c)
        s+=on+off
for i in sup:
    v=V[i];g=LV[i]
    if v['h'] in('service','living_street') or v['rot'] and v['car']<2 or g.length<6 or v['t'].get('surface') in('sett','cobblestone','paving_stones'):continue
    hw,c=v['hw'],v['car'];gra=v['h'] in('primary','secondary','motorway','trunk','motorway_link')
    if v['uno']:
        n=max(1,min(c,int(2*hw/2.6)))
        for k in range(1,n):guion(g,-hw+2*hw*k/n,2. if not gra else 3.,3.5 if not gra else 5.,.11)
    elif hw>2.45:
        if c>=4:
            for o in(-.13,.13):guion(g,o,6.,0.,.11)
            n=c//2
            for k in range(1,n):
                for s in(1,-1):guion(g,s*hw*k/n,3.,5.,.11)
        else:guion(g,0,2. if not gra else 3.,3.5 if not gra else 4.,.11)
    if v['h'] in('motorway','motorway_link','trunk'):
        for s in(1,-1):guion(g,s*(hw-.35),8.,0.,.15)
print('líneas',len(Q)-n0);n0=len(Q)
# ---- línea de detención
for c in D:
    if c['t']!='via' or not c.get('sen') or not any(D[s]['t']=='cruce' for s in c['sig']):continue
    g=LineString(c['p'])
    if g.length<9:continue
    x=g.length-4.3;a=np.array(g.interpolate(x).coords[0]);b=np.array(g.interpolate(x+.6).coords[0])-a;b/=np.linalg.norm(b);n=np.array([b[1],-b[0]]);w=V_w=U[c['w'][0]]['hw']*(2 if U[c['w'][0]]['uno'] else 1)/c['nc']/2-.15
    d,_=TCR.query(a)
    if d<2.4:a=a-b*2.6
    if c['sen']=='give_way':
        for k in np.arange(-w,w-.3,.8):linea_p(a+n*k,a+n*(k+.45),.38)
    else:linea_p(a-n*w,a+n*w,.4)
print('detención',len(Q)-n0);n0=len(Q)
# ---- rayas de las plazas
for x,y,h,w,l,t in SP:
    c=np.array([x,y]);u=np.array([math.cos(h),math.sin(h)]);n=np.array([-u[1],u[0]])
    if t=='linea':
        for s in(1,-1):linea_p(c+u*s*l/2-n*w/2,c+u*s*l/2+n*w/2,.09)
    else:
        for s in(1,-1):linea_p(c-u*l/2+n*s*1.23,c+u*l/2+n*s*1.23,.09)
print('rayas de plaza',len(Q)-n0)
Q=np.array(Q,np.float32);np.save('pinta.npy',Q)
# ---- tableros de puentes (la altura de los extremos, del relieve sin rebajar)
Z0_=np.load('relieve0.npy')
def alto0(x,y):
    x=np.clip((np.asarray(x)-X0)/E,0,Z0_.shape[1]-1.001);y=np.clip((np.asarray(y)-Y0)/E,0,Z0_.shape[0]-1.001);i=x.astype(int);j=y.astype(int);u=x-i;v=y-j
    return (Z0_[j,i]*(1-u)+Z0_[j,i+1]*u)*(1-v)+(Z0_[j+1,i]*(1-u)+Z0_[j+1,i+1]*u)*v
PU=[]
for v,g in zip(V,LV):
    if not v['pue']:continue
    L=g.length;n=max(1,int(L//8));p=np.array([g.interpolate(k/n,normalized=True).coords[0] for k in range(n+1)]);a,b=alto0(*p[0]),alto0(*p[-1]);PU.append({'p':p,'z':np.linspace(a,b,n+1),'hw':v['hw'],'h':v['h'],'n':v['n']})
# encadenar tramos seguidos de un mismo puente: la altura se interpola entre los dos extremos del conjunto
pun=defaultdict(list)
for i,q in enumerate(PU):
    for k in(q['n'][0],q['n'][-1]):pun[k].append(i)
vis=set()
for i in range(len(PU)):
    if i in vis:continue
    com=[i];st=[i];vis.add(i)
    while st:
        w_=PU[st.pop()]
        for k in(w_['n'][0],w_['n'][-1]):
            for j in pun[k]:
                if j not in vis and PU[j]['h']==PU[i]['h']:vis.add(j);com.append(j);st.append(j)
    if len(com)==1:continue
    ex=[k for j in com for k in(PU[j]['n'][0],PU[j]['n'][-1])];ext=[k for k,c in Counter(ex).items() if c==1]
    if len(ext)<2:continue
    e=np.array([P[k] for k in ext]);ze=alto0(*e.T)
    for j in com:
        d=np.linalg.norm(PU[j]['p'][:,None]-e[None],axis=2);w=1/(d+.5)**1.5;PU[j]['z']=(w*ze).sum(1)/w.sum(1)
print('puentes',len(PU),'hueco máx',max((q['z']-alto(*q['p'].T)).max() for q in PU));pickle.dump(PU,open('puentes.pkl','wb'))
# ---- árboles
A=[]
EDG=shapely.STRtree(ED)
for k,(x,y,t) in N.items():
    if t.get('natural')=='tree' and k in P:A.append((*P[k],{'palm':2}.get(t.get('leaf_type'),0)))
for i,(ns,t) in W.items():
    if t.get('natural')=='tree_row' and len(linea(ns))>1:
        g=LineString(linea(ns));A+=[(*g.interpolate(s).coords[0],0) for s in np.arange(1,g.length,7.)]
rr=random.Random(3)
for i,(ns,t) in W.items():
    d=0
    if t.get('natural')=='wood' or t.get('landuse')=='forest':d=95
    elif t.get('leisure')=='park':d=170
    elif t.get('natural')=='scrub':d=420
    elif t.get('landuse')=='orchard':d=140
    if d and len(ns)>3 and ns[0]==ns[-1]:
        p=Polygon(linea(ns));p=p if p.is_valid else p.buffer(0);p=p.buffer(-1.5)
        if p.is_empty:continue
        x0,y0,x1,y1=p.bounds;m=int(p.area/d);q=0
        shapely.prepare(p)
        for _ in range(m*4):
            x,y=rr.uniform(x0,x1),rr.uniform(y0,y1)
            if shapely.contains_xy(p,x,y):A.append((x,y,3 if t.get('landuse')=='orchard' else 1));q+=1
            if q>=m:break
# alineación en avenidas sin árboles dibujados
tr=cKDTree([a[:2] for a in A]);n1=len(A)
for i in sup:
    v=V[i]
    if v['h'] not in('primary','secondary','tertiary') or v['rot'] or LV[i].length<25:continue
    for s in np.arange(6,LV[i].length-6,9.):
        a=np.array(LV[i].interpolate(s).coords[0]);b=np.array(LV[i].interpolate(s+.5).coords[0])-a;b/=np.linalg.norm(b);n=np.array([b[1],-b[0]])
        for l in((1,-1) if not v['uno'] else (1,)):
            c=a+n*l*(v['hw']+1.1)
            if tr.query(c)[0]<14 or not shapely.contains_xy(URB,*c):continue
            A.append((*c,0))
A=np.array(A);pt=shapely.points(A[:,:2]);mal=np.zeros(len(A),bool)
i,j=TB.query(pt,predicate='dwithin',distance=.55);mal[i]=True;i,j=EDG.query(pt,predicate='dwithin',distance=1.2);mal[i]=True
SPR=shapely.STRtree([Point(s[0],s[1]) for s in SP]);i,j=SPR.query(pt,predicate='dwithin',distance=2.3);mal[i]=True
i=dentro(A[:,0],A[:,1]);A=A[~mal&i];print('árboles',len(A),Counter(A[:,2]))
np.save('arboles.npy',A)
# ---- farolas: las reales y una fila donde no hay ninguna dibujada
F=[P[k] for k,(x,y,t) in N.items() if t.get('highway')=='street_lamp' and k in P];TF=cKDTree(F);O=[]
nf=len(F);F=[tuple(f) for f in F]
for i in sup:
    v=V[i]
    if v['h']=='service' or v['h'].startswith('motorway') or LV[i].length<14:continue
    l0=1
    for s in np.arange(9,LV[i].length-5,27. if v['hw']>3 else 24.):
        a=np.array(LV[i].interpolate(s).coords[0]);b=np.array(LV[i].interpolate(s+.5).coords[0])-a;b/=np.linalg.norm(b);n=np.array([b[1],-b[0]])*l0;l0=-l0;c=a+n*(v['hw']+.55)
        if shapely.contains_xy(URB,*c) and TF.query(c)[0]>22:F.append(tuple(c))
F=np.array(F);pt=shapely.points(F);mal=np.zeros(len(F),bool);i,j=TB.query(pt,predicate='dwithin',distance=.2);mal[i]=True;i,j=EDG.query(pt,predicate='intersects');mal[i]=True;i,j=SPR.query(pt,predicate='dwithin',distance=1.6);mal[i]=True;F=F[~mal]
# que no se amontonen
ok=[];T_=cKDTree(F);q=np.ones(len(F),bool)
for a,b in T_.query_pairs(9):q[max(a,b)]=False
F=F[q];i=TL.nearest(shapely.points(F));g=[]
for f,k in zip(F,i):
    l=LV[sup[k]];c=np.array(l.interpolate(l.project(Point(f))).coords[0])-f;g.append(math.atan2(c[1],c[0]))
i=dentro(F[:,0],F[:,1]);F=np.column_stack([F,g])[i];print('farolas',len(F),'reales',nf);np.save('farolas.npy',F)
pickle.dump(CR,open('pasos.pkl','wb'))
