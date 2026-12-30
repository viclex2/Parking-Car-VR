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
