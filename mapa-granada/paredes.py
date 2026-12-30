import shapely.prepared
from edif_h import *
S=pickle.load(open('vol.pkl','rb'));TCO=np.load('tejado_color.npy');assert len(TCO)==len(S);ROJ=TCO[:,0]/(TCO[:,2]+.01);V,_=pickle.load(open('vias.pkl','rb'))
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
from PIL import Image as _I
_p=(np.asarray(_I.open('/home/claude/game/tex/gr_pila_diff.png').convert('RGB')).reshape(-1,1024,1024,3)[9]/255.)**2.2;LAD=_p.mean((0,1))*2.6     # lo que ya pone la textura de ladrillo
def lad(*c):return tuple(np.array(c)/LAD)
CAPITAL=Polygon([(-2700,-2350),(-250,-2450),(900,-2600),(1800,-2300),(3400,-1900),(3400,3880),(-2500,3880),(-2600,2100),(-3300,1650),(-3300,300)])
ADO=[[(.80,.70,.46)],[(.84,.78,.60)],[(.84,.83,.79)],[(.80,.70,.46),(.84,.78,.60)],[(.80,.50,.33),(.70,.42,.11),(.36,.075,.05),(.80,.52,.36),(.80,.68,.42)],[(.84,.83,.79),(.84,.78,.60)],[(.78,.62,.36),(.80,.50,.33)]]
PUE=[(8,(.84,.83,.79))]*4+[(8,(.80,.70,.48)),(8,(.80,.76,.62)),(8,(.76,.56,.32)),(8,(.70,.42,.14)),(8,(.76,.48,.34))]+[(9,lad(.60,.45,.26))]*4+[(9,lad(.40,.165,.09))]*3+[(9,lad(.50,.30,.18))]
BLO=[(8,(.76,.50,.24)),(8,(.76,.46,.32)),(8,(.80,.78,.72)),(8,(.72,.56,.34)),(9,lad(.46,.30,.18)),(9,lad(.40,.17,.10)),(9,lad(.60,.46,.28)),(8,(.70,.66,.56))]
# viviendas en hilera: parecidas a las de los dos lados
CID={};
for q,L in cl.items():
    A=sum(G[k].area for k in L);h=max(H[k] for k in L);m=max(L,key=lambda k:H[k]*1e4+G[k].area);CID[q]=(A,round((h-.6)/3),np.average(ROJ[L],weights=[G[k].area for k in L]),m)
def hilera():
    r=set()
    for q,(A,p,ro,m) in CID.items():
        if not(26<A<170 and 1<=p<=3 and ro>1.42 and S[m][2]=='viv'):continue
        v=set()
        for j in T.query(G[m].buffer(.5),predicate='intersects'):
            o=S[j][3]
            if o!=q:
                B,p2,r2,_=CID[o]
                if abs(p2-p)<=1 and .72<B/A<1.38 and r2>1.3:v.add(o)
        if len(v)>=1 and (len(v)>=2 or A<120):r.add(q)
    return r
HIL=hilera();print('casas en hilera',len(HIL))
# cada hilera lleva la gama de su manzana
_g=shapely.union_all([G[CID[q][3]].buffer(.4) for q in HIL]);_gl=list(getattr(_g,'geoms',[_g]));_gt=shapely.STRtree(_gl);GAMA={}
for q in HIL:
    p=G[CID[q][3]].representative_point();i=_gt.query(p,predicate='intersects');c=_gl[i[0]].centroid if len(i) else p;GAMA[q]=(round(c.x/70),round(c.y/70))
def estilo(k):
    """[capa base, tinte, patrón de arriba, patrón de abajo sin tiendas, con tiendas, teja]"""
    s=S[k];q=s[3]
    if q in EST:return EST[q]
    L=cl[q];h=max(S[x][1] for x in L);pl=max(1,round((h-.6)/3));ti=next((S[x][2] for x in L if S[x][2]!='patio'),'viv');g=G[L[0]].centroid;r=rnd(q);a=G[L[0]].area
    ca=CASCO.contains(g)
    capi=CAPITAL.contains(g);roja=CID[q][2]>1.42 or (CID[q][2]>1.2 and pl<=3 and a<260 and r.random()<.75)
    if q in HIL:
        r2=rnd(GAMA[q]);ga=r2.choice(ADO);e=[8,ga[0] if len(ga)==1 else r.choice(ga),r2.choice([16,16,17,18]),r2.choice([16,17,18,18]),18,1];EST[q]=e;return e
    if ti=='viv' and not capi and pl<=3 and a<420 and not ca:
        ca_,co_=r.choice(PUE);e=[ca_,co_,r.choice([19,19,20,17,20]),r.choice([19,20,19,20,18]),r.choice([19,20,1]),1 if roja else 0];EST[q]=e;return e
    if ti=='viv' and capi and not ca and 3<=pl<=5 and a<420:
        ca_,co_=r.choice(BLO);e=[ca_,co_,r.choice([21,21,22,20]),r.choice([21,22,21]),r.choice([1,2,3,21]),1 if roja else 0];EST[q]=e;return e
    if ti=='castillo':e=[7,(.62,.36,.22) if ALHAMBRA.buffer(150).contains(g) else (.55,.47,.36),15,15,15,0]
    elif ti=='iglesia':e=[7 if r.random()<.6 else 9,(.52,.46,.37),12,12,12,1]
    elif ti=='nave':e=[8,r.choice([(.60,.61,.62),(.66,.65,.60),(.50,.54,.58)]),13,11,11,0]
    elif ti=='publico':e=[r.choice([8,9,8]),r.choice([(.70,.68,.62),(.60,.58,.54),(.74,.72,.68)]),r.choice([10,14,1]),9,9,0]
    elif ti=='comercio' and pl<3:e=[8,r.choice([(.66,.66,.65),(.58,.56,.52)]),14,8,8,0]
    elif ti=='caseta':e=[8,(.62,.60,.55),15,11,11,1]
    elif ca:
        al=ALB.contains(g);e=[8,r.choice(PAL['albayzin' if al else 'casco']),r.choice([5,6,7,5] if not al else [6,7,8,6]),r.choice([4,5]),r.choice([1,2,3]) if not al else 5,1 if pl<=4 and (roja or r.random()<.7) else 0]
    elif pl<=3 and a<450:e=[8 if r.random()<.86 else 9,r.choice(PAL['casa']),r.choice([19,20,17,9]),r.choice([19,20,6]),r.choice([6,1]),1 if roja else 0]
    else:
        la=r.random()<.52;e=[9 if la else 8,r.choice([(.60,.50,.42),(.66,.55,.44),(.50,.36,.29),(.70,.62,.50)]) if la else r.choice(PAL['ens']),r.choice([0,1,3,11,21,22,22]),r.choice([0,9,22]),r.choice([1,2,3]),0]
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
pr=np.zeros((len(A),2));_li=np.array(calles,object)
if len(i[0]):
    q_=shapely.line_interpolate_point(_li[i[1]],shapely.line_locate_point(_li[i[1]],shapely.points(md[i[0]])));pr[i[0]]=shapely.get_coordinates(q_)-md[i[0]]
dd_=A[:,2:4]-A[:,0:2];LL_=np.linalg.norm(dd_,axis=1);nn_=np.stack([dd_[:,1],-dd_[:,0]],1)/np.maximum(LL_,1e-6)[:,None];mira=(pr*nn_).sum(1)/np.maximum(dc,.1);FR={}
for w in range(len(A)):
    if dc[w]<20 and mira[w]>.72 and LL_[w]>2.6 and WA[w][5]<-1e8:
        q=S[KW[w]][3];v=dc[w]-min(LL_[w],7)*.35
        if q not in FR or v<FR[q][0]:FR[q]=(v,w)
FRW={w for _,w in FR.values()};print('fachadas principales',len(FRW))
info={};BA=[];z0=alto(A[:,0],A[:,1]);z1=alto(A[:,2],A[:,3]);O=[]
for w,(k,x0,y0,x1,y1,vz,l,mix) in enumerate(WA):
    e=estilo(k);h=H[k];pl=max(1,round((h-.6)/3));fh=h/pl;r=rnd((k,round(x0),round(y0)));med=vz>-1e8
    zb0,zb1=(vz-.02,)*2 if med else (z0[w]-.35,z1[w]-.35)
    nb=round(l/3.) if l>1.9 else 0;ar=e[2];ab=e[4] if (cc[w]>0 and dc[w]<22 and r.random()<(.85 if cc[w]==2 else .6)) or r.random()<.10 else e[3]
    if dc[w]>26 and e[0] in(8,9) and ab<4:ab=0
    if S[k][3] in HIL:
        if w in FRW:ar,ab=e[2],e[3];nb=max(nb,2) if l>4.1 else nb
        elif dc[w]>17 or mira[w]<.3:ar=ab=23
        else:ar=ab=15
    if med or S[k][2]=='patio' or nb==0:ar=ab=15 if (nb<2 or r.random()<.7) else 10
    u=max(nb,1) if nb else l/3.
    c=np.array(e[1])*(1+r.uniform(-.03,.03));sd=r.randrange(8);info[w]=(nb,ar,ab,sd,fh,pl,tuple(c))
    if nb>=1 and ar in(0,3,4,5,6,7,9,11,16,17,18,19,20,21,22) and dc[w]<17 and not med and pl>1:BA.append((x0,y0,x1,y1,zr[k],fh,nb,min(pl,9),ar,sd))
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
        lu=float(TCO[k]@(.3,.59,.11));c=np.array((.46,.41,.37))*np.clip(lu/.17,.62,1.7)*np.array([1.,np.clip(1.55/max(ROJ[k],.8),.8,1.35)**.5,np.clip(1.75/max(ROJ[k],.8),.75,1.5)**.6])
        if not inn.is_empty:
            inn=inn.simplify(.5);al=d*.42;ring=o.buffer(.42 if H[k]<11 else .28,join_style=2,mitre_limit=2).difference(inn);B=shapely.prepared.prep(inn.buffer(.02))
            q=tri(ring);z=np.array([[al if B.contains(Point(p)) else -.08 for p in tt] for tt in q]);TR.append((k,q,z+zt[k],5,c))
            for x in (inn.geoms if hasattr(inn,'geoms') else [inn]):TR.append((k,tri(x),al+zt[k],5,c))
            continue
        TR.append((k,tri(g),zt[k],5,c));continue
    c=np.clip(TCO[k]*.62,.03,.75)
    TR.append((k,tri(g.simplify(.35)) if g.simplify(.35).geom_type=='Polygon' and g.simplify(.35).area>1 else tri(g),zt[k],6,c))
nt=sum(len(t[1]) for t in TR);X=np.zeros((nt,13),np.float32);p=0
for k,q,z,la,c in TR:
    m=len(q)
    if not m:continue
    a=X[p:p+m];a[:,0:2]=q[:,0];a[:,3:5]=q[:,1];a[:,6:8]=q[:,2];zz=np.broadcast_to(z if isinstance(z,np.ndarray) else np.full((m,3),z),(m,3));a[:,2]=zz[:,0];a[:,5]=zz[:,1];a[:,8]=zz[:,2];a[:,9]=la;a[:,10:13]=c;p+=m
print('triángulos de tejado',nt);np.save('tejados.npy',X)

# ---- lo que sobresale de las casas: porche, alero, toldos, aparatos de aire, muro y verjas de la entrada
SP,ZON,BAN=pickle.load(open('plazas.pkl','rb'));CA_=[LineString([P[k] for k in v['n']]).buffer(v['hw'],cap_style=2) for v in V if not v['pue'] and not v['tun']]+BAN+[z[0] for z in ZON];TCA=shapely.STRtree(CA_);_TOD=pickle.load(open('zanjas.pkl','rb'))['TOD'];shapely.prepare(_TOD)
XT,XC,XL,XR=[],[],[],[];CJ=[]                   # triángulos (3x3), color, capa ; choques
def cara(p,c,la,rf=None):
    XR.append(rf if rf is not None else (p[0][0],p[0][1],p[0][2]-1e3))
    XT.append(np.array([[p[0],p[1],p[2]],[p[0],p[2],p[3]]]));XC.append((c,c));XL.append((la,la))
class Marco:
    def __init__(s,o,u,n):s.o,s.u,s.n=o,u,n
    def p(s,x,y,z):q=s.o+s.u*x+s.n*y;return (q[0],q[1],z)
    def caja(s,x0,x1,y0,y1,z0,z1,c,la=8,abajo=False,tras=True):
        p=s.p;m=p((x0+x1)/2,(y0+y1)/2,(z0+z1)/2);cara((p(x0,y1,z0),p(x1,y1,z0),p(x1,y1,z1),p(x0,y1,z1)),c,la,m);cara((p(x0,y0,z1),p(x0,y1,z1),p(x1,y1,z1),p(x1,y0,z1)),c,la,m);cara((p(x0,y0,z0),p(x0,y1,z0),p(x0,y1,z1),p(x0,y0,z1)),c,la,m);cara((p(x1,y0,z0),p(x1,y1,z0),p(x1,y1,z1),p(x1,y0,z1)),c,la,m)
        if tras:cara((p(x0,y0,z0),p(x1,y0,z0),p(x1,y0,z1),p(x0,y0,z1)),c,la,m)
        if abajo:cara((p(x0,y0,z0),p(x0,y1,z0),p(x1,y1,z0),p(x1,y0,z0)),c,la,m)
TERR=(.42,.19,.095);VERJ=[(.02,.022,.022)]*4+[(.022,.05,.032),(.09,.045,.025)];TOL=[((.66,.62,.52),(.34,.12,.08)),((.70,.66,.52),(.62,.44,.16)),((.66,.62,.52),(.34,.12,.08)),((.62,.58,.50),(.20,.16,.13)),((.05,.26,.17),(.05,.26,.17))]
nv=np_=nt_=0
def toldo(M,x0,x1,z,sale,cae,co,k=8):
    for i in range(k):
        a,b=x0+(x1-x0)*i/k,x0+(x1-x0)*(i+1)/k;c=co[i%2];p=M.p
        cara((p(a,.02,z),p(b,.02,z),p(b,sale,z-cae),p(a,sale,z-cae)),c,8,p(a,-50,z-cae));cara((p(b,.02,z-.015),p(a,.02,z-.015),p(a,sale,z-cae-.015),p(b,sale,z-cae-.015)),tuple(q*.55 for q in c),8,p(a,0,z+1e3));cara((p(a,sale,z-cae-.2),p(b,sale,z-cae-.2),p(b,sale,z-cae),p(a,sale,z-cae)),c,8,p(a,-50,z-cae-.1))
def libre_(M,l,y0,y1,yo):
    q=Polygon([M.p(.1,y0,0)[:2],M.p(l-.1,y0,0)[:2],M.p(l-.1,y1,0)[:2],M.p(.1,y1,0)[:2]])
    return not any(j!=yo and G[j].intersection(q).area>.15 for j in T.query(q,predicate='intersects')) and not _TOD.intersects(q)
for q,(_,w) in FR.items():
    k=KW[w];s=S[k]
    if s[2]!='viv' or w not in info:continue
    nb,ar,ab,sd,fh,pl,col=info[w];l=LL_[w];a=A[w,:2];u=dd_[w]/l;n=nn_[w];M=Marco(a,u,n);r=rnd((q,'x'));zb=(z0[w]+z1[w])/2;zc=float(zr[k]);bw=l/max(nb,1);e=estilo(k);hil=q in HIL;casa=pl<=3
    if casa and e[5] and l>3:M.caja(0,l,0,.40,zt[k]-.24,zt[k]-.09,TERR if hil and e[1][0]<.835 and r.random()<.8 else tuple(min(.9,c*1.02) for c in e[1]) if e[0]==8 else (.72,.70,.64),8,True,False)
    if casa and nb>=2 and not CASCO.contains(Point(a)):
        # hasta dónde llega la entrada
        y=0.;
        for y in np.arange(.4,13,.35):
            pt=Point(a+u*l/2+n*y)
            if len(TCA.query(pt,predicate='intersects')):break
        else:y=99.
        fo=y-1.75
        hay=1.1<fo<9 and (hil or not CAPITAL.contains(Point(a)) or fo>2.2)
        fo=min(fo,3.3 if hil else 5.) if hay else 0
        if hay and not libre_(M,l,.3,fo+.2,k):hay=False
        if ab in(16,17,18) and (hay or y>3.):
            for i in range(nb):
                if [18,16][(i+sd+1)%2]!=18:continue
                x0,x1=i*bw+.02,(i+1)*bw-.02;pz=min(1.15,fo-.2) if hay else .7;zt_=zc+fh;p=M.p;c=(.44,.36,.31)
                cara((p(x0,0,zt_+.32),p(x1,0,zt_+.32),p(x1,pz+.15,zt_-.04),p(x0,pz+.15,zt_-.04)),c,5);M.caja(x0,x1,0,pz,zt_-.24,zt_-.06,TERR if e[1][0]<.835 else e[1],8,True,False)
                for xx in(x0,x1-.26):M.caja(xx,xx+.26,pz-.28,pz-.02,zb-.3,zt_-.22,lad(.34,.17,.10) if r.random()<.6 else e[1],9 if r.random()<.6 else 8,False,True)
                M.caja(x0,x1,0,pz,zb-.4,zc+.13,(.40,.22,.15),6,False,False);np_+=1
        if hay:
            ver=r.choice(VERJ);mu=e[1] if e[0]==8 and r.random()<.7 else r.choice([(.50,.40,.28),(.42,.38,.33),(.62,.55,.44)]);za,zd=(float(alto(*(a+u*t+n*fo)))+.10 for t in(0,l));zz=min(za,zd)-.4;zm=(za+zd)/2;pu=[i for i in range(nb) if [18,16][(i+sd+1)%2]==18] or [0];i=pu[0];gx=(i*bw+.25) if i*bw<.1 else i*bw+bw-1.25;gara=[j for j in range(nb) if j not in pu]
            hu=[(gx,gx+1.0,1.62)]
            if gara and (r.random()<.86):j=gara[0];c_=(j+.5)*bw;hu.append((max(.25,c_-1.3),min(l-.25,c_+1.3),1.55))
            hu.sort();x=0
            for h0,h1,al in hu+[(l,l,0)]:
                if h0-x>.12:
                    M.caja(x,h0,fo-.18,fo,zz,zm+1.02,mu,8 if mu==e[1] else 7);M.caja(x+.02,h0-.02,fo-.11,fo-.07,zm+1.02,zm+1.5,ver,6)
                if h1>h0:
                    M.caja(h0+.02,h1-.02,fo-.11,fo-.06,zm-.03,zm+al,ver,6)
                    for xx in(h0-.22,h1):
                        if -.05<xx<l-.1:M.caja(max(0,xx),max(0,xx)+.24,fo-.22,fo+.03,zz,zm+1.62,mu,8 if mu==e[1] else 7);M.caja(max(0,xx)-.03,max(0,xx)+.27,fo-.25,fo+.06,zm+1.62,zm+1.70,TERR,8,True)
                x=max(x,h1)
            for xx in(0,l-.12):M.caja(xx,xx+.12,.0,fo-.1,zz,zm+1.12,mu,8 if mu==e[1] else 7,False,False)
            c=a+u*l/2+n*(fo-.1);CJ.append((*c,l/2,.13,math.atan2(u[1],u[0])));nv+=1
    # toldos y aire acondicionado
    if casa and pl>=2 and nb and r.random()<.42:
        i=r.randrange(nb);kb=r.randrange(1,pl) if r.random()<.75 or hil else 0;co=r.choice(TOL);b0=i*bw+bw*.12;toldo(M,b0,b0+bw*.76,zc+kb*fh+min(2.62,fh-.12),1.0,.75,co);nt_+=1
    if pl>=2 and nb and r.random()<(.55 if hil else .4):
        for _ in range(1 if casa else 2):
            i=r.randrange(nb+1);x=min(max(.1,i*bw-.4),l-.95);kb=r.randrange(1,pl);M.caja(x,x+.82,.03,.33,zc+kb*fh+1.9,zc+kb*fh+2.45,(.74,.74,.71),8,True,False)
nb_=0;_ca=shapely.STRtree(CA_)
for i,(ns,t) in W.items():
    b=t.get('barrier')
    if b not in('wall','fence','hedge','retaining_wall','guard_rail') or 'building' in t:continue
    l=linea(ns)
    if len(l)<2:continue
    hh=num(t.get('height'))or {'wall':1.9,'fence':1.7,'hedge':1.35,'retaining_wall':1.0,'guard_rail':.75}[b];hh=min(hh,3.5);g=.14 if b!='hedge' else .38;r=rnd(i);c,la={'wall':(r.choice([(.80,.78,.72),(.62,.56,.46),(.70,.62,.48)]),8),'fence':((.05,.06,.055),6),'hedge':((.10,.17,.045),3),'retaining_wall':((.44,.42,.38),6),'guard_rail':((.5,.5,.5),6)}[b]
    for a_,b_ in zip(l,l[1:]):
        L=math.dist(a_,b_)
        if L<.3:continue
        n_=max(1,math.ceil(L/6.));u=(np.array(b_)-a_)/L;n=np.array([u[1],-u[0]])
        for k in range(n_):
            o=np.array(a_)+u*L*k/n_;w=L/n_;m=o+u*w/2;pm=Point(m)
            if len(_ca.query(pm,predicate='dwithin',distance=.25)) or not dentro(*m) or _TOD.contains(pm):continue
            z_0,z_1=float(alto(*o)),float(alto(*(o+u*w)));lo=min(z_0,z_1);hi=(z_0+z_1)/2+hh;M=Marco(o,u,n)
            if b=='fence':
                M.caja(0,w,-.02,.02,hi-.06,hi,c,la);M.caja(0,w,-.02,.02,lo+.10,lo+.16,c,la)
                for x in np.arange(0,w,.38):
                    p_=M.p;cara((p_(x,0,lo-.1),p_(x+.035,0,lo-.1),p_(x+.035,0,hi),p_(x,0,hi)),c,la,p_(x,-9,hi));cara((p_(x,0,lo-.1),p_(x+.035,0,lo-.1),p_(x+.035,0,hi),p_(x,0,hi)),c,la,p_(x,9,hi))
            else:M.caja(0,w,-g/2,g/2,lo-.3,hi,c,la)
            CJ.append((*m,w/2,g/2+.02,math.atan2(u[1],u[0])));nb_+=1
print('muros y setos del mapa',nb_)
XT=np.concatenate(XT);_r=np.repeat(np.array(XR,float),2,0);_n=np.cross(XT[:,1]-XT[:,0],XT[:,2]-XT[:,0]);_f=(_n*(XT.mean(1)-_r)).sum(1)<0;XT[_f]=XT[_f][:,::-1];print('caras giradas',_f.mean());XT=XT.astype(np.float32);XC=np.array(XC,np.float32).reshape(-1,3);XL=np.array(XL,np.uint8).ravel();np.savez('extra.npz',t=XT,c=XC,l=XL,cj=np.array(CJ,np.float32).reshape(-1,5));print('vallas',nv,'porches',np_,'toldos',nt_,'triángulos',len(XT))
