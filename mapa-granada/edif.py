"""Edificios reales: plantas, tipo de fachada, paredes que se ven y tejados."""
from base import *
import math,re,random,hashlib
from collections import defaultdict,Counter
def num(s,d=0.):
    m=re.match(r'[\d.]+',str(s or ''));return float(m[0]) if m else d
Z=np.load('relieve.npy');X0,Y0,E=-10200,-4500,4.
def alto(x,y):
    x=np.clip((np.asarray(x)-X0)/E,0,Z.shape[1]-1.001);y=np.clip((np.asarray(y)-Y0)/E,0,Z.shape[0]-1.001);i=x.astype(int);j=y.astype(int);u=x-i;v=y-j
    return (Z[j,i]*(1-u)+Z[j,i+1]*u)*(1-v)+(Z[j+1,i]*(1-u)+Z[j+1,i+1]*u)*v
CASCO=Polygon([(-450,-150),(-380,500),(-250,1300),(900,1400),(2300,1150),(2300,600),(1900,150),(1400,-450),(900,-900),(250,-900),(-200,-450)])
ALHAMBRA=Polygon([(430,60),(420,330),(800,420),(1500,330),(1700,0),(1300,-250),(700,-150)])
def poli(ns):
    if len(ns)<4 or ns[0]!=ns[-1]:return None
    p=Polygon([P[n] for n in ns if n in P]);p=p if p.is_valid else p.buffer(0)
    if p.geom_type=='MultiPolygon':p=max(p.geoms,key=lambda q:q.area)
    return p if p.geom_type=='Polygon' and p.area>4 else None
CO=[];PA=[]
for i,(ns,t) in W.items():
    if 'building:part' in t:
        if t['building:part'] in('no',):continue
        p=poli(ns)
        if p:PA.append((p,t))
    elif 'building' in t and t['building']!='no':
        p=poli(ns)
        if p:CO.append((p,t))
    elif t.get('historic') in('tower','city_wall','castle','citywalls') or t.get('barrier')=='city_wall':
        if ns[0]==ns[-1]:
            p=poli(ns)
            if p and p.area<2500:CO.append((p,{**t,'building':'tower' if t.get('historic')=='tower' else 'castle'}))
        else:
            l=LineString(linea(ns)) if len(linea(ns))>1 else None
            if l is not None and l.length>4:CO.append((l.buffer(.9,cap_style=2,join_style=2),{**t,'building':'muralla','height':t.get('height','6')}))
for i,(m,t) in R.items():
    if ('building' in t or 'building:part' in t) and t.get('type')=='multipolygon':
        for ty,x,ro in m:
            if ty=='way' and ro=='outer' and x in W:
                p=poli(W[x][0])
                if p:(PA if 'building:part' in t else CO).append((p,t))
print('contornos',len(CO),'partes',len(PA))
T=shapely.STRtree([c[0] for c in CO]);cen=[p.representative_point() for p,_ in PA];a,b=T.query(cen,predicate='within')
de={}
for x,y in zip(a,b):
    if x not in de or CO[y][0].area<CO[de[x]][0].area:de[x]=y
cub=defaultdict(float)
for x,y in de.items():cub[y]+=PA[x][0].area
L=[]                                          # polígono, altura, tipo, clave
def alt(t,tb):
    h=num(t.get('height') or tb.get('height') if t is tb else t.get('height'))
    if h:return min(h,75)
    n=num(t.get('building:levels') or (tb.get('building:levels') if t is tb else 0),-1)
    if n<0:n=num(tb.get('building:levels'),1)
    return n*3.0+.6 if n>0 else 0
def tipo(t):
    b=t.get('building','yes')
    if b in('church','cathedral','chapel','monastery') or t.get('amenity')=='place_of_worship':return 'iglesia'
    if b in('castle','tower','muralla','gatehouse') or t.get('historic') in('castle','tower','city_gate','fort'):return 'castillo'
    if b in('industrial','warehouse','storage_tank','hangar'):return 'nave'
    if b in('retail','commercial','supermarket'):return 'comercio'
    if b in('office','public','school','university','hospital','civic','government','sports_hall','hotel','train_station'):return 'publico'
    if b in('garage','garages','carport','service','shed','hut','barn','greenhouse'):return 'caseta'
    return 'viv'
for x,(p,t) in enumerate(PA):
    c=CO[de[x]] if x in de else (p,{})
    if t.get('building:part') in('roof','balcony','canopy') or c[1].get('building')=='ruins':continue
    h=alt(t,c[1])
    if h<2:continue
    ti=tipo(c[1]) if c[1] else 'viv'
    L.append([p,h,ti,de.get(x,-x-1)])
for y,(p,t) in enumerate(CO):
    if cub[y]>.45*p.area or t.get('building') in('roof','ruins','carport','construction'):continue
    h=alt(t,t) or 3.6;ti=tipo(t)
    if ti=='castillo' and ALHAMBRA.contains(p.centroid):h=max(h,9 if t.get('building')!='muralla' else 6)
    if ti=='iglesia' and not t.get('height'):h=max(h,9.5)
    q=p.difference(shapely.union_all([PA[k][0] for k in T2.query(p)])) if 0 else p
    L.append([q,h,ti,y])
print('volúmenes',len(L),Counter(l[2] for l in L))
# recortar solapes: el más alto manda y a los demás se les quita ese trozo
for l in L:
    g=l[0].simplify(.22);l[0]=g if g.is_valid and g.geom_type=='Polygon' and g.area>3 else l[0]
TT=shapely.STRtree([l[0] for l in L])
G=[l[0] for l in L];i,j=TT.query(G,predicate='overlaps');i2,j2=TT.query(G,predicate='contains')
qu=defaultdict(set)
for x,y in list(zip(i,j))+list(zip(i2,j2)):
    if x!=y and (L[x][1],x)>(L[y][1],y):qu[y].add(x)
S=[]
for k,l in enumerate(L):
    g=l[0]
    if qu.get(k):
        g=g.difference(shapely.union_all([G[x] for x in qu[k]]).buffer(.02))
    for q in (g.geoms if hasattr(g,'geoms') else [g]):
        if q.geom_type=='Polygon' and q.area>3.5:S.append([Polygon(q.exterior,[r for r in q.interiors if Polygon(r).area>120]),l[1],l[2],l[3]])
# patios interiores pequeños: se tapan a la altura del vecino más bajo (no se ven desde la calle)
U=shapely.union_all([s[0].buffer(.12,join_style=2) for s in S],grid_size=.05);n=0;TS=shapely.STRtree([s[0] for s in S])
for g in U.geoms:
    for r in g.interiors:
        q=Polygon(r)
        if 2<q.area<170:
            k=TS.query(q.buffer(.6),predicate='intersects')
            if len(k):S.append([q.buffer(.08,join_style=2),min(S[x][1] for x in k),'patio',S[k[0]][3]]);n+=1
print('finales',len(S),'patios tapados',n)
pickle.dump(S,open('vol.pkl','wb'))
