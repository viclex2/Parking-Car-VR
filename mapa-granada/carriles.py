"""Red de carriles para el tráfico a partir de las calles reales."""
from base import *
import math,re,json,networkx as nx
V,ED=pickle.load(open('vias.pkl','rb'))
def num(s,d=0.):
    m=re.match(r'[\d.]+',str(s or ''));return float(m[0]) if m else d
def ok(v):
    if v['tun'] or v['h'] in('service','living_street'):return False
    if v['t'].get('access') in('no','private') or v['t'].get('motor_vehicle') in('no','private'):return False
    if not v['uno'] and v['hw']<2.3:return False
    return v['hw']>=1.45
U=[v for v in V if ok(v)];print('vías con tráfico',len(U))
# nudos
uso=collections.Counter()
for v in U:
    n=v['n']
    for i,k in enumerate(n):uso[k]+=1 if i in(0,len(n)-1) else 2
nud={k for k,c in uso.items() if c!=2}
rot=set()
for v in U:
    if v['rot']:rot|=set(v['n'])
# un nudo de grado 2 donde cambia de calle no es cruce; en rotondas todos los que tocan otra vía
toca=collections.defaultdict(set)
for a,v in enumerate(U):
    for k in v['n']:toca[k].add(a)
nud|={k for k in rot if any(not U[a]['rot'] for a in toca[k])}
# tramos entre nudos (unir los de grado 2)
adj=collections.defaultdict(list)            # nodo -> [(vecino, vía, sentido)]
for a,v in enumerate(U):
    for x,y in zip(v['n'],v['n'][1:]):
        if x!=y:adj[x].append((y,a,1));adj[y].append((x,a,-1))
hecho=set();TR=[]                            # {n:[nodos], w:[vía por arista], d:[sentido]}
def sigue(x,y,a,s):
    ns=[x,y];ws=[a];ds=[s];hecho.add((x,y,a));hecho.add((y,x,a))
    while y not in nud:
        o=[q for q in adj[y] if (y,q[0],q[1]) not in hecho]
        if len(o)!=1:break
        z,a,s=o[0];ns.append(z);ws.append(a);ds.append(s);hecho.add((y,z,a));hecho.add((z,y,a));y=z
        if len(ns)>4000:break
    return {'n':ns,'w':ws,'d':ds}
for x in list(nud):
    for y,a,s in adj[x]:
        if (x,y,a) not in hecho:TR.append(sigue(x,y,a,s))
print('tramos',len(TR),'nudos',len(nud))
def lon(ns):return sum(math.dist(P[a],P[b]) for a,b in zip(ns,ns[1:]))
for t in TR:t['l']=lon(t['n']);t['rot']=any(U[a]['rot'] for a in t['w'])
# grupos de nudos: cruces de calles dobles
pa={k:k for k in nud}
def raiz(k):
    while pa[k]!=k:pa[k]=pa[pa[k]];k=pa[k]
    return k
for t in sorted(TR,key=lambda t:t['l']):
    a,b=t['n'][0],t['n'][-1]
    if a in pa and b in pa and not t['rot'] and a not in rot and b not in rot and t['l']<17:
        ra,rb=raiz(a),raiz(b)
        if ra!=rb:
            g=[k for k in nud if raiz(k) in(ra,rb)]
            if max(math.dist(P[p],P[q]) for p in g for q in g)<34:pa[ra]=rb
gr=collections.defaultdict(list)
for k in nud:gr[raiz(k)].append(k)
radio={}
for r,g in gr.items():
    h=max([U[a]['hw'] for k in g for a in toca[k]]+[2]);radio[r]=h+1.6
def corta(L,g,r):
    """quita de la línea (que empieza en el grupo) lo que cae dentro del cruce"""
    ln=LineString(L);z=unary=shapely.union_all([Point(P[k]).buffer(r) for k in g]);d=ln.difference(z)
    if d.is_empty:return None
    if d.geom_type!='LineString':d=max(d.geoms,key=lambda q:q.length)
    return list(d.coords)
def despl(L,o):
    """desplaza la línea o metros a la derecha"""
    L=np.array(L);
    if abs(o)<.01:return L
    d=np.diff(L,axis=0);d/=np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-6);n=np.stack([d[:,1],-d[:,0]],1)
    m=np.vstack([n[:1],(n[:-1]+n[1:]),n[-1:]]);nn=np.linalg.norm(m,axis=1,keepdims=True);m/=np.maximum(nn,1e-3)
    c=np.ones(len(L));c[1:-1]=np.clip(1/np.maximum((m[1:-1]*n[1:]).sum(1),.5),1,1.6);return L+m*(o*c)[:,None]
def muestra(L,e=4.):
    g=LineString(L);n=max(1,int(round(g.length/e)));return np.array([g.interpolate(i/n,normalized=True).coords[0] for i in range(n+1)])
C=[]
def nuevo(p,t,v,**k):C.append({'p':np.round(np.asarray(p),2),'t':t,'v':round(float(v),1),'sig':[],**k});return len(C)-1
ent=collections.defaultdict(list);sal=collections.defaultdict(list)   # grupo -> carriles que llegan / salen
PR={'motorway':5,'trunk':5,'primary':4,'secondary':3,'tertiary':2,'unclassified':1,'residential':1}
sen={k:t.get('highway') for k,(x,y,t) in N.items() if t.get('highway') in('traffic_signals','give_way','stop')}
def vel(L,vm):
    """velocidad que admite la curva más cerrada"""
    L=np.array(L)
    if len(L)<3:return vm
    a,b,c=L[:-2],L[1:-1],L[2:];A=np.abs((b[:,0]-a[:,0])*(c[:,1]-a[:,1])-(b[:,1]-a[:,1])*(c[:,0]-a[:,0]))/2
    r=np.linalg.norm(b-a,axis=1)*np.linalg.norm(c-b,axis=1)*np.linalg.norm(c-a,axis=1)/np.maximum(4*A,1e-6);return max(3.2,min(vm,math.sqrt(2.0*r.min())))
def via(L,vm,i0,g0,g1,**k):
    """una vía larga se parte en trozos para que cada uno lleve su velocidad"""
    q=muestra(L);n=len(q)-1;m=max(1,int(round(n/14)));ids=[]
    for i in range(m):
        a,b=i*n//m,(i+1)*n//m;c=q[a:b+1];ids.append(nuevo(c,'via',vel(q[max(0,a-1):b+2],vm),**k))
    for x,y in zip(ids,ids[1:]):C[x]['sig']=[y]
    ent[g1].append(ids[-1]);sal[g0].append(ids[0]);return ids
ANI={}                                        # tramo de rotonda -> carril
for ti,t in enumerate(TR):
    n=t['n'];ws=[U[a] for a in t['w']];w0=max(ws,key=lambda w:w['hw']);hw=min(w['hw'] for w in ws);a,b=n[0],n[-1]
    if a not in pa or b not in pa:continue
    ga,gb=raiz(a),raiz(b)
    if ga==gb and not t['rot'] and t['l']<60:continue
    uno=any(w['uno'] for w in ws);cla=min((w['h'].replace('_link','') for w in ws),key=lambda h:-PR.get(h,1));vm=min(np.median([w['v'] for w in ws])/3.6,25.)*(.93 if cla!='residential' else .85)
    if uno:
        i=next(i for i,w in enumerate(ws) if w['uno']);sg=t['d'][i]
        if any(w['uno'] and d!=sg for w,d in zip(ws,t['d'])):continue
        if sg<0:n=n[::-1];a,b=b,a;ga,gb=gb,ga
    L=[P[k] for k in n]
    if t['rot']:
        L=despl(L,max(0,hw-2.0));ANI[ti]=nuevo(muestra(L,2.5),'anillo',min(6.5,vel(muestra(L,5),8)),a=a,b=b);continue
    L1=corta(L,gr[ga],radio[ga]);L1=L1 and corta(L1[::-1],gr[gb],radio[gb])
    if not L1 or LineString(L1).length<3:continue
    L1=L1[::-1];car=min(w['car'] for w in ws)
    pr=PR.get(cla,1)-(.5 if 'link' in w0['h'] else 0)
    def freno(ns):
        # semáforo, stop o ceda cerca del final
        s=0;r=None
        for p,q in zip(ns[::-1],ns[-2::-1]):
            if p in sen and s<32 and r is None and not(p in nud and sen[p]!='traffic_signals'):r=sen[p]
            s+=math.dist(P[p],P[q])
        return r
    if uno:
        nc=max(1,min(3,car,int(2*hw/2.7)));an=2*hw/nc
        for i in range(nc):via(despl(L1,hw-an*(i+.5)),vm,ti,ga,gb,nudo=gb,pr=pr,car=i,nc=nc,sen=freno(n),tr=ti,w=[t['w'][-1],t['w'][0]])
    else:
        f=[num(w['t'].get('lanes:forward'),0) for w in ws][0];k=max(1,car//2);nc=max(1,min(2,k,int(hw/2.7)));an=hw/nc
        for LL,g0,g1,ns,wi in((L1,ga,gb,n,[t['w'][-1],t['w'][0]]),(L1[::-1],gb,ga,n[::-1],[t['w'][0],t['w'][-1]])):
            for i in range(nc):via(despl(LL,hw-an*(i+.5)),vm,ti,g0,g1,nudo=g1,pr=pr,car=i,nc=nc,sen=freno(ns),tr=ti,w=wi)
print('vías',len(C),'rotonda',len(ANI))
def bez(a,b,e=1.2):
    p0,d0=a[-1],a[-1]-a[-2];p1,d1=b[0],b[1]-b[0];d0=d0/np.linalg.norm(d0);d1=d1/np.linalg.norm(d1);k=np.linalg.norm(p1-p0);co=float(d0@d1);h=k*(.36 if co>.9 else .42 if co>0 else .55)
    s=np.linspace(0,1,max(3,int(k*1.15/e)+1))[:,None];return p0*(1-s)**3+3*(p0+d0*h)*s*(1-s)**2+3*(p1-d1*h)*s*s*(1-s)+p1*s**3
def ang(a,b):
    u=C[a]['p'][-1]-C[a]['p'][-2];v=C[b]['p'][1]-C[b]['p'][0];return math.degrees(math.atan2(u[0]*v[1]-u[1]*v[0],u@v))
# prohibiciones de giro
proh=collections.defaultdict(set);solo=collections.defaultdict(set)
for m,t in R.values():
    r=t.get('restriction','')
    if not r:continue
    f=[x for ty,x,ro in m if ro=='from'];to=[x for ty,x,ro in m if ro=='to'];vi=[x for ty,x,ro in m if ro=='via' and ty=='node']
    for a in f:
        for b in to:(proh if r.startswith('no') else solo)[(a,vi[0] if vi else 0)].add(b)
# ---- rotondas
por_ini={C[c]['a']:c for c in ANI.values()};por_fin={C[c]['b']:c for c in ANI.values()}
for c in ANI.values():
    s=por_ini.get(C[c]['b'])
    if s is not None:C[c]['sig'].append(s)
def trozo(c,ini,m):
    """primeros o últimos m metros de un carril"""
    L=LineString(C[c]['p']);m=min(m,L.length*.5);return m
cru=collections.defaultdict(list)
for g,ks in gr.items():
    E,S=ent.get(g,[]),sal.get(g,[])
    k=ks[0]
    if k in rot:
        an=por_ini.get(k);pr=por_fin.get(k)
        for e in E:
            if an is None:continue
            # se incorpora un poco más allá del nudo: la entrada termina donde empieza el tramo de anillo siguiente
            x=nuevo(bez(C[e]['p'],C[an]['p']),'entrada',5.0,cede=[q for q in (pr,an) if q is not None]);C[e]['sig'].append(x);C[x]['sig']=[an]
        for s in S:
            if pr is None:continue
            x=nuevo(bez(C[pr]['p'],C[s]['p']),'salida',5.5);C[pr]['sig'].append(x);C[x]['sig']=[s]
        continue
    if not E or not S:continue
    for e in E:
        op=[]
        for s in S:
            A=ang(e,s);wi=U[C[e]['w'][0]]['id'];wo=U[C[s]['w'][1]]['id']
            if abs(A)>150 or C[e]['tr']==C[s]['tr'] and abs(A)>100:continue
            if any(wo in proh.get((wi,k),()) for k in ks+[0]):continue
            so=set().union(*[solo.get((wi,k),set()) for k in ks+[0]])
            if so and wo not in so:continue
            gi='recto' if abs(A)<32 else ('izq' if A>0 else 'der');op.append((gi,s,A))
        nc=C[e]['nc'];ca=C[e]['car']
        for gi,s,A in op:
            # carril derecho gira a la derecha, el izquierdo a la izquierda, recto cada uno en el suyo
            ns,cs=C[s]['nc'],C[s]['car']
            if gi=='der' and (ca!=0 or cs!=0):continue
            if gi=='izq' and (ca!=nc-1 or cs!=ns-1):continue
            if gi=='recto' and not(cs==min(ca,ns-1)):continue
            p=bez(C[e]['p'],C[s]['p']);x=nuevo(p,'cruce',min(C[e]['v'],C[s]['v'],vel(p,12.) if gi!='recto' else 11.),g=gi,de=e,conf=[]);C[e]['sig'].append(x);C[x]['sig']=[s];cru[g].append(x)
# cruces sin alternativa real (una sola entrada útil) y conflictos
for g,L in cru.items():
    G={x:LineString(C[x]['p']) for x in L}
    for x in L:
        for y in L:
            if x<y and C[x]['de']!=C[y]['de'] and G[x].distance(G[y])<1.95:C[x]['conf'].append(y);C[y]['conf'].append(x)
# ---- quedarse con la parte por la que siempre se puede seguir
G=nx.DiGraph();G.add_nodes_from(range(len(C)));G.add_edges_from((i,s) for i,c in enumerate(C) for s in c['sig'])
B=max(nx.strongly_connected_components(G),key=len);mp={o:i for i,o in enumerate(sorted(B))};print('carriles',len(C),'conectados',len(B),'km',sum(LineString(C[i]['p']).length for i in B)/1000)
D=[]
for o in sorted(B):
    c=C[o];c['sig']=[mp[s] for s in c['sig'] if s in mp]
    for k in('conf','cede'):
        if k in c:c[k]=[mp[s] for s in c[k] if s in mp]
    if 'de' in c:c['de']=mp[c['de']]
    D.append(c)
# ---- semáforos y preferencia
SEM=[];gid={}
ult=[c for c in D if c['t']=='via' and any(D[s]['t']=='cruce' for s in c['sig'])]
porg=collections.defaultdict(list)
for c in ult:porg[c['nudo']].append(c)
for g,L in porg.items():
    hay=any(c['sen']=='traffic_signals' for c in L) or any(sen.get(k)=='traffic_signals' for k in gr[g])
    con=any(D[x]['conf'] for c in L for x in c['sig'])
    for c in L:c['prio']=round((c['pr']-(3 if c['sen'] in('give_way','stop') else 0))*2)
    if not hay or not con:continue
    a=[math.atan2(*(c['p'][-1]-c['p'][-2])[::-1]) for c in L]
    # dos fases: la calle principal y las que la cruzan
    ej=a[max(range(len(L)),key=lambda i:L[i]['pr'])];fs=[0 if abs(math.cos(x-ej))>.72 else 1 for x in a]
    if len(set(fs))<2:continue
    gid[g]=len(gid);vis=set()
    for c,x,f in zip(L,a,fs):
        c['sem']=[gid[g],0];c['fase']=f
        if c['car']==0:
            hw=U[c['w'][0]]['hw'];q=c['p'][-1];u=np.array([math.cos(x),math.sin(x)]);r=np.array([u[1],-u[0]]);w=hw/c['nc'] if not U[c['w'][0]]['uno'] else 2*hw/c['nc']
            SEM.append([*np.round(q+r*(w/2+.75)-u*1.2,2).tolist(),round(x,3),f,gid[g],0])
print('semáforos',len(gid),'postes',len(SEM),'rotondas',len(ANI))
print(collections.Counter(c['t'] for c in D),'pt',sum(len(c['p']) for c in D))
cor=[c for c in D if c['t']=='via' and LineString(c['p']).length<6];print('vías cortas',len(cor))
pickle.dump((D,SEM,U,TR,gr,radio),open('carriles.pkl','wb'))
