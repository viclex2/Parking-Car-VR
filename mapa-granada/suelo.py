"""Suelo por teselas de 200 m: calzada, acera, bordillo, plazas, verde, agua y pintura."""
from edif_h import *
import sys,struct,zlib
V,_e=pickle.load(open('vias.pkl','rb'));D,SEM,U,TR_,gr,radio=pickle.load(open('carriles.pkl','rb'));SP,ZON,BAN=pickle.load(open('plazas.pkl','rb'));VOL=pickle.load(open('vol.pkl','rb'))
TA=200
import shapely.geometry.base as _b
for _n in('difference','intersection','union'):
    def _f(a,b,grid_size=None,_o=getattr(shapely,_n)):
        try:return _o(a,b,grid_size=.004 if grid_size is None else grid_size)
        except Exception:return _o(shapely.set_precision(a.buffer(0),.01),shapely.set_precision(b.buffer(0),.01),grid_size=.01)
    setattr(_b.BaseGeometry,_n,_f)
EDP=[s[0] for s in VOL if s[2]!='patio' or True];TED=shapely.STRtree(EDP)
def poli(ns):
    if len(ns)<4 or ns[0]!=ns[-1]:return None
    p=Polygon([P[n] for n in ns if n in P]);p=p if p.is_valid else p.buffer(0);return p if not p.is_empty and p.area>6 else None
CAL=[];CE=[]                                   # calzadas de asfalto y de empedrado
for v in V:
    if v['tun'] or v['pue']:continue
    g=LineString([P[k] for k in v['n']]);b=g.buffer(v['hw'],quad_segs=3);emp=v['t'].get('surface') in('sett','cobblestone','paving_stones','unhewn_cobblestone','pebblestone') or (v['h']=='living_street' and CASCO.contains(g.centroid) and v['t'].get('surface')!='asphalt');(CE if emp else CAL).append(b)
CAL+=[z[0].intersection(z[0].buffer(.01)) for z in ZON if z[1]==0]+BAN
LOT=[z[0] for z in ZON if z[1]==1]
AG,VE,TI,PE,CU,DE=[],[],[],[],[],[]            # agua, verde, tierra, peatonal, cultivo, deporte
for i,(ns,t) in list(W.items())+[(k,([],t)) for k,(m,t) in R.items() if t.get('type')=='multipolygon']:
    if ns:p=poli(ns)
    else:
        o=[poli(W[x][0]) for ty,x,ro in R[i][0] if ty=='way' and ro=='outer' and x in W];o=[q for q in o if q]
        if not o:continue
        p=shapely.union_all(o);h=[poli(W[x][0]) for ty,x,ro in R[i][0] if ty=='way' and ro=='inner' and x in W];h=[q for q in h if q];p=p.difference(shapely.union_all(h)) if h else p
    if p is None or 'building' in t:continue
    lu,le,na=t.get('landuse'),t.get('leisure'),t.get('natural')
    if na=='water' or t.get('waterway')=='riverbank' or le=='swimming_pool' or t.get('amenity')=='fountain':AG.append(p)
    elif le=='pitch' or le=='track':DE.append((p,t.get('surface') or ('grass' if t.get('sport') in('soccer','rugby') else 'dura')))
    elif lu in('grass','forest','flowerbed','village_green','meadow','recreation_ground') or le in('garden',) or na in('wood','scrub','grassland','heath') :VE.append(p)
    elif le=='park':TI.append(p)
    elif t.get('highway')=='pedestrian' or t.get('place')=='square' or (t.get('highway')=='footway' and t.get('area')=='yes'):PE.append(p)
    elif lu in('farmland','orchard','greenfield','farmyard','brownfield','construction') or na in('shingle','sand','bare_rock'):CU.append((p,lu))
for i,(ns,t) in W.items():
    if t.get('highway')=='pedestrian' and t.get('area')!='yes' and len(linea(ns))>1:PE.append(LineString(linea(ns)).buffer(2.6,quad_segs=2))
    if t.get('waterway')=='river' and t.get('tunnel')!='yes' and len(linea(ns))>1:AG.append(LineString(linea(ns)).buffer(5.5 if 'Genil' in t.get('name','') else 2.6))
print('agua',len(AG),'verde',len(VE),'parque',len(TI),'peatonal',len(PE),'cultivo',len(CU),'deporte',len(DE))
# zona urbana: donde hay acera
C0=shapely.union_all(shapely.buffer([e.centroid for e in EDP],38,quad_segs=2),grid_size=.5);URB=C0.buffer(12,quad_segs=2).buffer(-20,quad_segs=2)
URBP=[g for g in (URB.geoms if hasattr(URB,'geoms') else [URB]) if g.area>9000];URB=shapely.union_all(URBP);shapely.prepare(URB);print('urbano km2',URB.area/1e6)
pickle.dump(URB,open('urb.pkl','wb'))
class Cap:
    def __init__(s,L):s.L=[g for g in L];s.T=shapely.STRtree(s.L)
    def en(s,b):
        i=s.T.query(b,predicate='intersects');return [s.L[k] for k in i]
def une(L,b=None):
    if not L:return Polygon()
    g=shapely.union_all(L,grid_size=.02);return g.intersection(b) if b is not None else g
kCAL,kCE,kLOT,kAG,kVE,kTI,kPE,kCU=map(Cap,(CAL,CE,LOT,AG,VE,TI,PE,[c[0] for c in CU]));CLA={id(c[0]):(4 if c[1]=='orchard' else 5 if c[1] not in('farmland','farmyard') else [0,0,1,2,2,3][i*7919%6]) for i,c in enumerate(CU)};kDE=Cap([d[0] for d in DE]);sDE={id(d[0]):d[1] for d in DE}
def polis(g):
    if g.is_empty:return []
    if g.geom_type=='Polygon':return [g]
    return [q for q in getattr(g,'geoms',[]) if q.geom_type=='Polygon' and q.area>.02]
URB_V=None
def subida(q):
    """cuánto sube la acera sobre la calzada en esos puntos"""
    return np.where(shapely.contains_xy(URB,q[:,0],q[:,1]),.12,.02)
def trocea(g,e,b):
    """corta en cuadros de e metros para que siga el relieve y lo triangula"""
    x0,y0,x1,y1=b.bounds;gs=polis(g)
    if not gs:return np.zeros((0,3,2))
    xs=np.arange(x0,x1-.1,e);ys=np.arange(y0,y1-.1,e);ce=np.array([box(x,y,min(x+e,x1),min(y+e,y1)) for x in xs for y in ys]);T=shapely.STRtree(gs);i,j=T.query(ce,predicate='intersects')
    if not len(i):return np.zeros((0,3,2))
    r=shapely.intersection(np.array(gs,object)[j],ce[i],grid_size=.01);r=[q for g in r for q in polis(g)]
    if not r:return np.zeros((0,3,2))
    t=shapely.constrained_delaunay_triangles(np.array(r,object));c=shapely.get_coordinates(t).reshape(-1,4,2)[:,:3];a=np.abs((c[:,1,0]-c[:,0,0])*(c[:,2,1]-c[:,0,1])-(c[:,1,1]-c[:,0,1])*(c[:,2,0]-c[:,0,0]));return c[a>.004]
def malla(ti,tj):
    x=np.arange(2,TA,4.)+ti*TA;y=np.arange(2,TA,4.)+tj*TA;X,Y=np.meshgrid(x,y);z=alto(X,Y);r=[]
    for n in(3,4,6,8,10,14,20):
        e=TA/n;u=(X-ti*TA)/e;v=(Y-tj*TA)/e;i=np.floor(u);j=np.floor(v);u-=i;v-=j;f=lambda a,b:alto(ti*TA+(i+a)*e,tj*TA+(j+b)*e)
        r.append((e,np.percentile(abs(z-((f(0,0)*(1-u)+f(1,0)*u)*(1-v)+(f(0,1)*(1-u)+f(1,1)*u)*v)),[95,98.5])))
    a=next((e for e,(p,q) in r if q<.055),8.);b=next((e for e,(p,q) in r if p<.10),14.3);return a,max(b,14.3)
def tesela(ti,tj):
    m1,m2=malla(ti,tj)
    b=box(ti*TA,tj*TA,(ti+1)*TA,(tj+1)*TA);B=b.buffer(14,join_style=2)
    K=[];ne=TED.query(B,predicate='intersects');ed=une([EDP[k] for k in ne],B)
    cal=une(kCAL.en(B));ce=une(kCE.en(B)).difference(cal);tod=cal.union(ce)
    tod=tod.buffer(2.4,quad_segs=2).buffer(-2.4,quad_segs=2)                 # esquinas redondeadas
    ced=ed.buffer(.25,join_style=2);tod=tod.difference(ced).simplify(.09);ce=tod.intersection(ce.buffer(.02));cal=tod.difference(ce)
    lot=une(kLOT.en(B)).difference(ced).difference(tod);du=tod.union(lot)
    urbano=URB.intersects(b);bor=Polygon()
    libre=b.difference(du)
    out=[]
    def saca(g):
        nonlocal libre
        q=g.intersection(libre)
        if not q.is_empty:libre=libre.difference(g)
        return q
    pe=saca(une(kPE.en(b)));ag=saca(une(kAG.en(b)));cer=saca(tod.buffer(2.6,quad_segs=2).intersection(URB)) if urbano else Polygon()
    dep=[(saca(d),sDE[id(d)]) for d in kDE.en(b)];ve=saca(une(kVE.en(b)));pa=saca(une(kTI.en(b)));cul=[(saca(une([g for g in kCU.en(b) if CLA[id(g)]==k])),*q) for k,q in enumerate(((3,(.62,.86,.50)),(4,(1.0,.84,.52)),(4,(.60,.47,.36)),(3,(.95,1.02,.62)),(4,(.74,.66,.47)),(4,(.72,.67,.55))))]
    pat=libre.intersection(URB).intersection(shapely.union_all([EDP[k] for k in ne]).buffer(7,quad_segs=1).buffer(-1.5,quad_segs=1)) if urbano and len(ne) else Polygon();ti_=libre.difference(pat)
    casco=CASCO.intersects(b)
    # capa, tinte, malla, nivel (0 calzada, 1 acera, 2 agua)
    for g,la,c,e,nv in((cal,0,(.115,.115,.12),m1,0),(ce,2,(.86,.84,.80),m1,0),(lot,0,(.145,.143,.14),m1,0),(cer,1,(.315,.31,.295),m2,1),(pe,2 if casco else 1,(.90,.86,.80) if casco else (.36,.34,.305),m2,1),(ag,-1,(.05,.085,.08),25,2),(ve,3,(1.,1.,1.),m2,1),(pa,4,(.86,.74,.58),m2,1),*[(g_,la_,c_,max(m2,25),1) for g_,la_,c_ in cul],(pat,6,(.27,.26,.24),m2,1),(ti_,3,(1.45,1.18,.72),max(m2,25),1)):
        g=g.intersection(b)
        if not g.is_empty:out.append((trocea(g,e,b),la,c,nv))
    for g,s in dep:out.append((trocea(g.intersection(b),25,b),3 if s in('grass','artificial_turf') else 6,(.9,1.05,.8) if s in('grass','artificial_turf') else (.16,.26,.20),1))
    # tapa de bordillos: pared vertical por el lado de la calzada
    cu_=[]
    if urbano and not du.is_empty:
        l=du.intersection(b).boundary.difference(b.boundary.buffer(.05)).difference(ed.buffer(.35)).intersection(URB)
        for s in (l.geoms if hasattr(l,'geoms') else [l]):
            if s.geom_type!='LineString':continue
            c=np.array(s.coords)
            for p,q in zip(c,c[1:]):
                L=math.dist(p,q)
                if L<.03:continue
                n=max(1,int(L//(m1*1.3)))
                for k in range(n):cu_.append((*(p+(q-p)*k/n),*(p+(q-p)*(k+1)/n)))
        # orientación: la calzada queda a la derecha o a la izquierda según el punto medio
        if cu_:
            cu_=np.array(cu_);m=(cu_[:,:2]+cu_[:,2:])/2;d=cu_[:,2:]-cu_[:,:2];d/=np.linalg.norm(d,axis=1,keepdims=True);n=np.stack([d[:,1],-d[:,0]],1);shapely.prepare(du);de=shapely.contains_xy(du,*(m+n*.06).T);cu_=np.where(de[:,None],cu_,cu_[:,[2,3,0,1]])
    # máscara de lo que está a ras de calzada (0,5 m)
    from PIL import Image,ImageDraw
    im=Image.new('1',(TA*2,TA*2),0);dr=ImageDraw.Draw(im);f=lambda r:[((x-ti*TA)*2-.5,(y-tj*TA)*2-.5) for x,y in r.coords]
    llano=du.union(ag) if not urbano else du.union(b.difference(URB))
    for g in polis(llano.intersection(B)):
        dr.polygon(f(g.exterior),fill=1)
        for r in g.interiors:dr.polygon(f(r),fill=0)
    return out,np.array(cu_).reshape(-1,4),np.packbits(np.array(im,bool),axis=1,bitorder='little').tobytes()
if __name__=='__main__':
    k,n=int(sys.argv[1]),int(sys.argv[2]);res={};import time;t0=time.time()
    X=[(i,j) for i in range(math.floor(LIM[0]/TA),math.ceil(LIM[2]/TA)) for j in range(math.floor(LIM[1]/TA),math.ceil(LIM[3]/TA)) if i*TA>=-3700 or -2600<=j*TA<2800]
    for q,(i,j) in enumerate(X):
        if q%n!=k:continue
        try:res[i,j]=tesela(i,j)
        except Exception as e:print('FALLO',i,j,repr(e)[:200],flush=True)
        if len(res)%100==0:print(len(res),round(time.time()-t0),flush=True)
        if len(sys.argv)>3 and len(res)>=int(sys.argv[3]):break
    pickle.dump(res,open(f'suelo_{k}.pkl','wb'));print('hecho',len(res),sum(len(o[0]) for r in res.values() for o in r[0]),round(time.time()-t0))
