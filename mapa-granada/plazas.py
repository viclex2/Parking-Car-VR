"""Plazas de aparcamiento: las dibujadas en el mapa real y, donde la calle da de sí, en línea junto al bordillo."""
from edif_h import *
V,ED=pickle.load(open('vias.pkl','rb'));D,SEM,U,TR,gr,radio=pickle.load(open('carriles.pkl','rb'))
ZJ=pickle.load(open('zanjas.pkl','rb'));ED=ED+[g.buffer(.6) for g in getattr(ZJ['ABI'],'geoms',[ZJ['ABI']])];TE=shapely.STRtree(ED);LV=[LineString([P[k] for k in v['n']]) for v in V];BV=[g.buffer(v['hw'],cap_style=2) for g,v in zip(LV,V)]
vis=[i for i,v in enumerate(V) if not v['tun'] and not v['pue']];TV=shapely.STRtree([BV[i] for i in vis]);TL=shapely.STRtree([LV[i] for i in vis])
S=[];ocu={}                                    # plazas: x,y,rumbo,w,l,tipo,z ; malla de 6 m para no pisarse
def rect(x,y,h,l,w):
    c,s=math.cos(h),math.sin(h);return Polygon([(x+a*c*l/2-b*s*w/2,y+a*s*l/2+b*c*w/2) for a,b in((-1,-1),(1,-1),(1,1),(-1,1))])
def cabe(x,y,h,l,w,q,calz=True):
    """q: rectángulo; no pisa edificios, otras plazas ni calzadas"""
    k=(int(x//8),int(y//8))
    for i in range(-1,2):
        for j in range(-1,2):
            for o in ocu.get((k[0]+i,k[1]+j),()):
                if o.intersection(q).area>.25:return False
    if len(TE.query(q,predicate='intersects')):return False
    if calz:
        for i in TV.query(q,predicate='intersects'):
            if BV[vis[i]].intersection(q).area>.5:return False
    return True
def pon(x,y,h,l,w,t,q=None,**k):
    q=q or rect(x,y,h,l,w);ocu.setdefault((int(x//8),int(y//8)),[]).append(q);S.append((x,y,h,w,l,t))
def areas(t0):
    for i,(ns,t) in W.items():
        if t.get('amenity')=='parking' and t.get('parking') in t0:
            p=poli(ns)
            if p:yield p,t
def poli(ns):
    if len(ns)<4 or ns[0]!=ns[-1]:return None
    p=Polygon([P[n] for n in ns if n in P]);p=p if p.is_valid else p.buffer(0)
    if p.geom_type=='MultiPolygon':p=max(p.geoms,key=lambda q:q.area)
    return p if p.geom_type=='Polygon' and p.area>8 else None
ZON=[]                                         # polígonos de aparcamiento (asfalto)
# ---- 1. bandas junto a la calle
for p,t in areas(('street_side','lane')):
    ZON.append((p,0));i=TL.nearest(p.representative_point());g=LV[vis[i]];hw=V[vis[i]]['hw'];c=np.array(p.exterior.coords);s=[g.project(Point(q)) for q in c]
    s0,s1=min(s),max(s)
    if s1-s0<3 or p.distance(g)>25:continue
    m=g.interpolate((s0+s1)/2);u=np.array(g.interpolate((s0+s1)/2+.5).coords[0])-m.coords[0];u/=np.linalg.norm(u)+1e-9;r=np.array(p.representative_point().coords[0])-m.coords[0];lado=1 if u[0]*r[1]-u[1]*r[0]<0 else -1      # 1 = derecha
    fo=p.area/max(s1-s0,1);o=t.get('orientation') or ('parallel' if fo<2.9 else 'perpendicular' if fo>4.3 else 'diagonal')
    if o=='parallel' or fo<2.9:pa,l,w,ty=5.5,5.1,2.0,'linea'
    elif o=='diagonal' :pa,l,w,ty=3.25,4.6,2.35,'espiga'
    else:pa,l,w,ty=2.5,min(5.,max(4.3,fo)),2.35,'bateria'
    x=s0+pa/2
    while x<s1-pa/2+.3:
        a=np.array(g.interpolate(x).coords[0]);b=np.array(g.interpolate(min(x+1,g.length)).coords[0])-np.array(g.interpolate(max(0,x-1)).coords[0]);b/=np.linalg.norm(b)+1e-9;n=np.array([b[1],-b[0]])*lado
        li=LineString([a,a+n*30]).intersection(p)
        if not li.is_empty and li.length>1.3:
            q0=np.array(li.centroid.coords[0]);h=math.atan2(b[1],b[0])
            if ty=='linea':
                if lado<0 and not V[vis[i]]['uno']:h+=math.pi
            elif ty=='bateria':h=math.atan2(n[1],n[0])
            else:h=math.atan2(*( (n*.77+b*.64*(1 if lado>0 or V[vis[i]]['uno'] else -1))[::-1]))
            q=rect(*q0,h,l,w)
            if q.intersection(p).area>.72*q.area and cabe(*q0,h,l,w,q,False):pon(*q0,h,l,w,ty,q)
        x+=pa
print('junto a la calle',len(S))
# ---- 2. aparcamientos de superficie
PAS=[LV[i] for i in vis if V[i]['h']=='service'];TP=shapely.STRtree(PAS)
n0=len(S)
for p,t in areas(('surface',None)):
    if p.area<60:continue
    ZON.append((p,1));pi=p.buffer(.3);L=[PAS[i].intersection(pi) for i in TP.query(p,predicate='intersects')];L=[g for l in L for g in (l.geoms if hasattr(l,'geoms') else [l]) if g.geom_type=='LineString' and g.length>6];q1=len(S)
    pasi=shapely.union_all([l.buffer(2.7,cap_style=2) for l in L]) if L else Polygon()
    L.sort(key=lambda l:-l.length)
    for l in L:
        for lado in(1,-1):
            x=1.4
            while x<l.length-1.2:
                a=np.array(l.interpolate(x).coords[0]);b=np.array(l.interpolate(min(x+.8,l.length)).coords[0])-np.array(l.interpolate(max(0,x-.8)).coords[0]);b/=np.linalg.norm(b)+1e-9;n=np.array([b[1],-b[0]])*lado;c=a+n*(2.95+2.45);h=math.atan2(n[1],n[0]);q=rect(*c,h,4.8,2.4)
                if q.intersection(pi).area>.93*q.area and q.intersection(pasi).area<1.2 and cabe(*c,h,4.8,2.4,q,False):pon(*c,h,4.8,2.45,'bateria',q)
                x+=2.5
    if len(S)-q1<p.area/90:                    # sin pasillos dibujados: filas según la forma
        R=p.minimum_rotated_rectangle;c=np.array(R.exterior.coords)[:4]
        if np.linalg.norm(c[1]-c[0])<np.linalg.norm(c[2]-c[1]):c=np.roll(c,-1,0)
        u=(c[1]-c[0]);lu=np.linalg.norm(u);u/=lu;v=(c[2]-c[1]);lv=np.linalg.norm(v);v/=lv
        y=2.7;k=0
        while y<lv-2.2:
            x=1.6
            while x<lu-1.2:
                a=c[0]+u*x+v*y;h=math.atan2(*( (v if k%2 else -v)[::-1]));q=rect(*a,h,4.8,2.4)
                if q.intersection(p).area>.96*q.area and cabe(*a,h,4.8,2.4,q):pon(*a,h,4.8,2.45,'bateria',q)
                x+=2.5
            y+=5. if k%2 else 11.2;k+=1
print('en aparcamientos',len(S)-n0)
# ---- 3. en línea donde cabe
n0=len(S);nudo=set();uso=Counter()
for i in vis:
    for j,k in enumerate(V[i]['n']):uso[k]+=1 if j in(0,len(V[i]['n'])-1) else 2
cruz=[k for k,c in uso.items() if c>2];TN=shapely.STRtree([Point(P[k]) for k in cruz]);PZ=[Point(x,y) for x,y in (P[k] for k,(a,b,t) in N.items() if t.get('highway') in('crossing','traffic_signals','bus_stop') and k in P)];TZ=shapely.STRtree(PZ);TPAR=shapely.STRtree([z[0] for z in ZON])
VER=[]
for i,(ns,t) in W.items():
    if t.get('leisure') in('park','garden','pitch') or t.get('landuse') in('grass','forest','cemetery') or t.get('natural') in('water','wood') or t.get('barrier')=='wall':
        g=poli(ns)
        if g:VER.append(g)
TG=shapely.STRtree(VER);PEA=[LineString(linea(ns)) for ns,t in W.values() if t.get('highway')=='pedestrian' and len(linea(ns))>1];TPE=shapely.STRtree(PEA)
BAN=[]
for i in vis:
    v=V[i]
    if v['h'] not in('residential','tertiary','unclassified','secondary') or v['rot'] or v['car']>2 and v['h']!='residential':continue
    g=LV[i];r=rnd=random.Random(v['id'])
    if g.length<18:continue
    tg=v['t']
    for lado,nom in((1,'right'),(-1,'left')):
        si=tg.get('parking:'+nom) or tg.get('parking:both')
        if si in('no','separate','no_parking'):continue
        if v['h'] in('secondary',) and not si:continue
        if not si and r.random()<(.30 if v['uno'] else .12):continue
        x=2.75
        while x<g.length-2.7:
            a=np.array(g.interpolate(x).coords[0]);b=np.array(g.interpolate(min(x+2.6,g.length)).coords[0])-np.array(g.interpolate(max(0,x-2.6)).coords[0]);b/=np.linalg.norm(b)+1e-9;n=np.array([b[1],-b[0]])*lado;c=a+n*(v['hw']+1.08);q=rect(*c,math.atan2(b[1],b[0]),5.3,2.1);pc=Point(c)
            # queda acera detrás, lejos de cruces, pasos y paradas
            f=rect(*(a+n*(v['hw']+1.9)),math.atan2(b[1],b[0]),5.3,3.8)
            ok=(si or len(TE.query(pc,predicate='dwithin',distance=15))) and not len(TE.query(f,predicate='intersects')) and not len(TN.query(pc,predicate='dwithin',distance=11+v['hw'])) and not len(TZ.query(pc,predicate='dwithin',distance=5.5)) and not len(TPAR.query(q,predicate='intersects')) and not len(TG.query(q,predicate='intersects')) and not len(TPE.query(q,predicate='intersects')) and cabe(*c,0,5.3,2.1,q)
            if ok:
                h=math.atan2(b[1],b[0])+(math.pi if lado<0 and not v['uno'] else 0);pon(*c,h,5.3,2.05,'linea',q);BAN.append(rect(*(a+n*(v['hw']+.95)),math.atan2(b[1],b[0]),5.5,2.5));x+=5.5
            else:x+=2.
print('en línea junto al bordillo',len(S)-n0,'total',len(S))
pickle.dump((S,ZON,BAN),open('plazas.pkl','wb'))
