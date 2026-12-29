"""Calles: anchos reales según el hueco entre fachadas, y relieve suavizado bajo ellas."""
from base import *
from scipy.ndimage import gaussian_filter,distance_transform_edt,map_coordinates
from PIL import Image,ImageDraw
import tifffile,re
def num(s,d=0.):
    m=re.match(r'[\d.]+',str(s or ''));return float(m[0]) if m else d
# ---- edificios (contorno) para medir el hueco de las calles
ED=[]
for i,(ns,t) in W.items():
    if ('building' in t or 'building:part' in t) and t.get('building') not in('roof','carport') and t.get('building:part')!='roof' and ns[0]==ns[-1] and len(ns)>3:
        p=Polygon(linea(ns));p=p if p.is_valid else p.buffer(0)
        if p.area>2 and not p.is_empty:ED.append(p)
print('edificios',len(ED))
TE=shapely.STRtree(ED)
AN={'motorway':3.6,'motorway_link':4.0,'trunk':3.5,'trunk_link':3.8,'primary':3.2,'primary_link':3.6,'secondary':3.15,'secondary_link':3.6,'tertiary':3.1,'tertiary_link':3.6,'residential':3.0,'living_street':2.9,'unclassified':3.0,'service':2.9}
V=[]
for i,(ns,t) in W.items():
    h=t.get('highway')
    if h not in VIAS or t.get('area')=='yes':continue
    q=[n for n in ns if n in P]
    if len(q)<2:continue
    g=LineString([P[n] for n in q])
    if g.length<1:continue
    c=g.centroid
    if not(LIM[0]-250<c.x<LIM[2]+250 and LIM[1]-250<c.y<LIM[3]+250):continue
    tun=t.get('tunnel') in('yes','avalanche_protector') or num(t.get('layer'))<0
    pue=t.get('bridge') in('yes','viaduct')
    uno=t.get('oneway')=='yes' or t.get('junction') in('roundabout','circular') or h=='motorway' or h.endswith('_link') and t.get('oneway')!='no'
    car=int(num(t.get('lanes'))) or (1 if uno else 2)
    if h in('service','living_street') and not uno and not t.get('lanes'):car=1
    if t.get('junction') in('roundabout','circular'):uno=True
    a=AN[h]*car+(1.0 if car==1 else 0.3);a+=2.6 if h=='motorway' else 0
    hw=a/2
    if not pue and not tun:
        L=g.length;pts=[g.interpolate(s) for s in np.arange(min(4,L/2),max(L-3,L/2+.1),6)]
        idx,d=TE.query_nearest(pts,return_distance=True,all_matches=False,max_distance=30)
        if len(d):
            lib=np.percentile(np.concatenate([d,np.full(len(pts)-len(d),30.)]),12)
            hw=max(1.25,min(hw,lib-(.45 if h in('living_street','service') else .9)))
    V.append({'id':i,'n':q,'h':h,'hw':round(hw,2),'car':car,'uno':uno,'pue':pue,'tun':tun,'rot':t.get('junction') in('roundabout','circular'),'v':num(t.get('maxspeed'),{'motorway':90,'motorway_link':50,'primary':50,'secondary':40}.get(h,30)),'nom':t.get('name',''),'t':{k:v for k,v in t.items() if 'parking' in k or k in('service','turn:lanes','surface','lanes','lanes:forward','lanes:backward','access','motor_vehicle','bus','width','foot','oneway')},'capa':num(t.get('layer'))})
print(len(V),'vías',sum(v['tun'] for v in V),'túnel',sum(v['pue'] for v in V),'puente',collections.Counter(round(v['hw']) for v in V if v['h']=='residential'))
pickle.dump((V,ED),open('vias.pkl','wb'))
# ---- relieve a 4 m
z=tifffile.imread('mdt5.tif').astype(np.float32);z=z[::-1]     # sur -> norte
X0,Y0,E=-10200,-4500,4.0;NX,NY=3601,2251
gx=(X0+np.arange(NX)*E+10300)/5-.5;gy=(Y0+np.arange(NY)*E+4600)/5-.5
Z=map_coordinates(z,np.meshgrid(gy,gx,indexing='ij'),order=1,mode='nearest')
im=Image.new('L',(NX,NY),0);D=ImageDraw.Draw(im)
for v in V:
    if v['pue'] or v['tun']:continue
    D.line([((x-X0)/E,(y-Y0)/E) for x,y in(P[n] for n in v['n'])],fill=255,width=max(2,int(round(v['hw']*2/E))+1))
m=np.array(im)>0
zb=gaussian_filter(Z,1.2);w=m.astype(np.float32)
s=3.2;zr=gaussian_filter(Z*w,s)/np.maximum(gaussian_filter(w,s),1e-4)
d,(iy,ix)=distance_transform_edt(~m,return_indices=True);d*=E
k=np.clip((d-1)/14,0,1);k=k*k*(3-2*k);F=zr[iy,ix]*(1-k)+zb*k
F=gaussian_filter(F,.6);print('relieve',F.shape,F.min(),F.max(),'cambio máx',np.abs(F-Z)[m].max(),np.percentile(np.abs(F-Z)[m],[50,95,99]))
# ---- bajo los puentes la calle baja lo que haga falta para que se pueda pasar
def al(x,y):return map_coordinates(F,[[(y-Y0)/E],[(x-X0)/E]],order=1,mode='nearest')[0]
SU=[(LineString([P[k] for k in v['n']]),v) for v in V if not v['pue'] and not v['tun']];TS=shapely.STRtree([a for a,_ in SU]);DEP=np.zeros_like(F);nb=0
XX=X0+np.arange(NX)*E;YY=Y0+np.arange(NY)*E
for v in V:
    if not v['pue']:continue
    g=LineString([P[k] for k in v['n']]);a,b=g.coords[0],g.coords[-1];za,zb=al(*a),al(*b)
    for i in TS.query(g,predicate='crosses'):
        l,w=SU[i]
        if set((v['n'][0],v['n'][-1]))&set(w['n']):continue
        x=l.intersection(g);x=x if x.geom_type=='Point' else x.geoms[0];s=g.project(x)/g.length;zt=za*(1-s)+zb*s;f=al(x.x,x.y)-(zt-5.3)
        if f<.25 or f>6:continue
        nb+=1;R=36+f*9                                  # rampa suave a los dos lados
        L2=shapely.union_all([SU[j][0] for j in TS.query(x.buffer(R),predicate='intersects') if set(SU[j][1]['n'])&set(w['n'])]).intersection(x.buffer(R))
        i0,i1=int((x.x-R-20-X0)/E),int((x.x+R+20-X0)/E);j0,j1=int((x.y-R-20-Y0)/E),int((x.y+R+20-Y0)/E);gx_,gy_=np.meshgrid(XX[i0:i1],YY[j0:j1]);r=np.clip(np.hypot(gx_-x.x,gy_-x.y)/R,0,1);k=1-r*r*(3-2*r)
        d=shapely.distance(shapely.points(gx_,gy_),L2);q=np.clip((d-w['hw']-1.5)/11,0,1);q=1-q*q*(3-2*q);DEP[j0:j1,i0:i1]=np.maximum(DEP[j0:j1,i0:i1],f*k*q)
# junto a los extremos de cada puente, y en las calles que llegan a él, no se toca nada
for v in V:
    if not v['pue']:continue
    ex={v['n'][0],v['n'][-1]};c=np.array([P[k] for k in v['n']]);x0,y0=c.min(0)-75;x1,y1=c.max(0)+75;i0,i1=[int(np.clip((q-X0)/E,0,NX)) for q in(x0,x1)];j0,j1=[int(np.clip((q-Y0)/E,0,NY)) for q in(y0,y1)]
    if DEP[j0:j1,i0:i1].max()<.05:continue
    gx_,gy_=np.meshgrid(XX[i0:i1],YY[j0:j1]);pt=shapely.points(gx_,gy_)
    lle=[(LineString([P[k] for k in w['n']]),w['hw']) for _,w in SU if ex&{w['n'][0],w['n'][-1]}]+[(Point(P[k]),v['hw']) for k in ex]
    for l,h in lle:DEP[j0:j1,i0:i1]*=np.clip((shapely.distance(pt,l)-h-2.5)/8,0,1)
np.save('relieve0.npy',F.astype(np.float32));F=F-gaussian_filter(DEP,.5);print('pasos inferiores rebajados',nb)
np.save('relieve.npy',F.astype(np.float32))
