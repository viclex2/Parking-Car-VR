import shapely.prepared
from edif_h import *
S=pickle.load(open('vol.pkl','rb'));V,_=pickle.load(open('vias.pkl','rb'))
rnd=lambda k:random.Random(int(hashlib.md5(str(k).encode()).hexdigest()[:8],16))
G=[shapely.geometry.polygon.orient(s[0],1.0) for s in S];T=shapely.STRtree(G);n=len(G)
zr=np.array([np.median(alto(*np.array(g.exterior.coords).T)) for g in G]);H=np.array([s[1] for s in S]);zt=zr+H
# altura común dentro de la misma parcela: la referencia es la del contorno
cl=defaultdict(list)
for k,s in enumerate(S):cl[s[3]].append(k)
for L in cl.values():
    if 1<len(L)<60:zr[L]=np.average(zr[L],weights=[G[k].area for k in L])
zt=zr+H
calles=[];cla=[]
for v in V:
    if v['tun'] or v['pue'] or v['h'].startswith('motorway'):continue
    calles.append(LineString([P[k] for k in v['n']]));cla.append(2 if v['h'] in('primary','secondary') else 1 if v['h']=='tertiary' else 0)
for i,(ns,t) in W.items():
    if t.get('highway')=='pedestrian' and len(linea(ns))>1:calles.append(LineString(linea(ns)));cla.append(1)
TC=shapely.STRtree(calles);cla=np.array(cla)
# estilo por parcela
PAL={'albayzin':[(.80,.79,.75)]*6+[(.74,.70,.60),(.66,.58,.44)],'casco':[(.78,.76,.70),(.74,.69,.58),(.68,.57,.38),(.66,.50,.36),(.60,.42,.32),(.72,.72,.70),(.62,.62,.58),(.70,.62,.46)],'ens':[(.74,.72,.66),(.68,.64,.56),(.60,.55,.46),(.70,.66,.58),(.56,.52,.47),(.66,.60,.48),(.62,.63,.62)],'casa':[(.80,.79,.76),(.78,.76,.70),(.70,.62,.48),(.74,.68,.58),(.64,.50,.38)]}
ALB=Polygon([(-150,480),(-300,1000),(0,1350),(900,1400),(2300,1150),(2300,650),(1000,480),(300,430)])
EST={}
def estilo(k):
    """[capa base, tinte, patrón de arriba, patrón de abajo sin tiendas, con tiendas, teja]"""
    s=S[k];q=s[3]
    if q in EST:return EST[q]
    L=cl[q];h=max(S[x][1] for x in L);pl=max(1,round((h-.6)/3));ti=next((S[x][2] for x in L if S[x][2]!='patio'),'viv');g=G[L[0]].centroid;r=rnd(q);a=G[L[0]].area
    ca=CASCO.contains(g)
    if ti=='castillo':e=[7,(.62,.36,.22) if ALHAMBRA.buffer(150).contains(g) else (.55,.47,.36),15,15,15,0]
    elif ti=='iglesia':e=[7 if r.random()<.6 else 9,(.52,.46,.37),12,12,12,1]
    elif ti=='nave':e=[8,r.choice([(.60,.61,.62),(.66,.65,.60),(.50,.54,.58)]),13,11,11,0]
    elif ti=='publico':e=[r.choice([8,9,8]),r.choice([(.70,.68,.62),(.60,.58,.54),(.74,.72,.68)]),r.choice([10,14,1]),9,9,0]
    elif ti=='comercio' and pl<3:e=[8,r.choice([(.66,.66,.65),(.58,.56,.52)]),14,8,8,0]
    elif ti=='caseta':e=[8,(.62,.60,.55),15,11,11,1]
    elif ca:
        al=ALB.contains(g);e=[8,r.choice(PAL['albayzin' if al else 'casco']),r.choice([5,6,7,5] if not al else [6,7,8,6]),r.choice([4,5]),r.choice([1,2,3]) if not al else 5,1 if pl<=4 and r.random()<.9 else 0]
    elif pl<=3 and a<450:e=[8 if r.random()<.86 else 9,r.choice(PAL['casa']),r.choice([1,2,8,9]),r.choice([6,7,5]),r.choice([6,1]),1 if r.random()<.62 else 0]
    else:
        la=r.random()<.52;e=[9 if la else 8,r.choice([(.60,.50,.42),(.66,.55,.44),(.50,.36,.29),(.70,.62,.50)]) if la else r.choice(PAL['ens']),r.choice([0,1,2,3,4,11]),r.choice([0,9]),r.choice([1,2,3]),0]
    EST[q]=e;return e
WA=[];lote=6000
for a0 in range(0,n,lote):
    ks=range(a0,min(n,a0+lote));pt=[];ow=[];ed=[]
    for k in ks:
        for R in [G[k].exterior,*G[k].interiors]:
            c=np.array(R.coords)
            for p,q in zip(c,c[1:]):
                l=math.dist(p,q)
                if l<.08:continue
                m=max(1,int(math.ceil(l/1.4)));d=(q-p)/l;nn=np.array([d[1],-d[0]]);e=len(ed);ed.append((k,p,q,l,m))
                for i in range(m):pt.append(p+(q-p)*(i+.5)/m+nn*.3);ow.append(e)
    pt=np.array(pt);i,j=T.query(shapely.points(pt),predicate='intersects');ow=np.array(ow);kk=np.array([ed[o][0] for o in ow]);ve=np.full(len(pt),-1e9)
    ok=j!=kk[i];np.maximum.at(ve,i[ok],zt[j[ok]])
    p0=0
    for k,p,q,l,m in ed:
        vv=ve[p0:p0+m];p0+=m;x=0
        while x<m:
            y=x
            while y+1<m and abs(vv[y+1]-vv[x])<.35:y+=1
            if zt[k]-vv[x]>.35:WA.append((k,*(p+(q-p)*x/m),*(p+(q-p)*(y+1)/m),vv[x],l*(y+1-x)/m,vv.max()>-1e8))
            x=y+1
print('paredes',len(WA))
A=np.array([w[1:7] for w in WA]);KW=np.array([w[0] for w in WA]);md=(A[:,0:2]+A[:,2:4])/2
# distancia a la calle y categoría
i,d=TC.query_nearest(shapely.points(md),return_distance=True,all_matches=False,max_distance=30);dc=np.full(len(A),99.);cc=np.zeros(len(A));dc[i[0]]=d;cc[i[0]]=cla[i[1]]
BA=[];z0=alto(A[:,0],A[:,1]);z1=alto(A[:,2],A[:,3]);O=[]
for w,(k,x0,y0,x1,y1,vz,l,mix) in enumerate(WA):
    e=estilo(k);h=H[k];pl=max(1,round((h-.6)/3));fh=h/pl;r=rnd((k,round(x0),round(y0)));med=vz>-1e8
    zb0,zb1=(vz-.02,)*2 if med else (z0[w]-.35,z1[w]-.35)
    nb=round(l/3.) if l>1.9 else 0;ar=e[2];ab=e[4] if (cc[w]>0 and dc[w]<22 and r.random()<(.85 if cc[w]==2 else .6)) or r.random()<.10 else e[3]
    if dc[w]>26 and e[0] in(8,9) and ab<4:ab=0
    if med or S[k][2]=='patio' or nb==0:ar=ab=15 if (nb<2 or r.random()<.7) else 10
    u=max(nb,1) if nb else l/3.
    c=np.array(e[1])*(1+r.uniform(-.03,.03));sd=r.randrange(8)
    if nb>=1 and ar in(0,3,4,5,6,7,9,11) and dc[w]<17 and not med and pl>1:BA.append((x0,y0,x1,y1,zr[k],fh,nb,min(pl,9),ar,sd))
    O.append((x0,y0,x1,y1,zb0,zb1,zt[k],u,(zb0-zr[k])/fh,(zb1-zr[k])/fh,pl,*c,ar,ab,e[0],sd))
BA=np.array(BA,np.float32);np.save('balcones.npy',BA);print('paredes con balcón',len(BA));O=np.array(O,np.float32);np.save('paredes.npy',O);print(O.shape,'alto máx',H.max(),Counter(O[:,14].astype(int)).most_common(5))
# ---- tejados
TR=[]                                         # x,y,z (x3) , capa, r,g,b
def tri(p):return shapely.get_coordinates(shapely.constrained_delaunay_triangles(p)).reshape(-1,4,2)[:,:3]
for k,g in enumerate(G):
    e=estilo(k);r=rnd((k,'t'));t=e[5] and S[k][2] not in('patio',)
    if t and g.area>14:
        o=g.simplify(.6) if g.simplify(.6).geom_type=='Polygon' and g.simplify(.6).area>5 else g;mic=math.sqrt(g.area)*.5;d=min(3.2,mic*.42);inn=o.buffer(-d,join_style=2)
        if inn.is_empty or inn.geom_type!='Polygon':d*=.5;inn=o.buffer(-d,join_style=2)
        c=np.array((.46,.41,.37))*r.uniform(.8,1.15)
        if not inn.is_empty:
            inn=inn.simplify(.5);al=d*.42;ring=o.buffer(.28,join_style=2,mitre_limit=2).difference(inn);B=shapely.prepared.prep(inn.buffer(.02))
            q=tri(ring);z=np.array([[al if B.contains(Point(p)) else -.08 for p in tt] for tt in q]);TR.append((k,q,z+zt[k],5,c))
            for x in (inn.geoms if hasattr(inn,'geoms') else [inn]):TR.append((k,tri(x),al+zt[k],5,c))
            continue
        TR.append((k,tri(g),zt[k],5,c));continue
    c=np.array((.40,.245,.18) if r.random()<.35 else (.40,.39,.37))*r.uniform(.7,1.1)
    if S[k][2]=='nave':c=np.array((.62,.64,.66))
    TR.append((k,tri(g.simplify(.35)) if g.simplify(.35).geom_type=='Polygon' and g.simplify(.35).area>1 else tri(g),zt[k],6,c))
nt=sum(len(t[1]) for t in TR);X=np.zeros((nt,13),np.float32);p=0
for k,q,z,la,c in TR:
    m=len(q)
    if not m:continue
    a=X[p:p+m];a[:,0:2]=q[:,0];a[:,3:5]=q[:,1];a[:,6:8]=q[:,2];zz=np.broadcast_to(z if isinstance(z,np.ndarray) else np.full((m,3),z),(m,3));a[:,2]=zz[:,0];a[:,5]=zz[:,1];a[:,8]=zz[:,2];a[:,9]=la;a[:,10:13]=c;p+=m
print('triángulos de tejado',nt);np.save('tejados.npy',X)
