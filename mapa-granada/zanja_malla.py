"""Mallas de los pasos inferiores: calzada, bordillo, muros con su pretil, techo, boca y luces. Salen por teselas."""
from zanja_h import *
from scipy.spatial import cKDTree
TA=200;ZB=650.
pg=lambda g:[] if g.is_empty else [q for q in getattr(g,'geoms',[g]) if q.geom_type=='Polygon' and q.area>.02]
ls=lambda g:[] if g.is_empty else [q for q in getattr(g,'geoms',[g]) if q.geom_type in('LineString','LinearRing') and q.length>.05]
CU8=CUB.buffer(.08);CU3=CUB.buffer(.03);CU5=CUB.buffer(-.5);AB5=ABI.buffer(.05)
for g in(CU8,CU3,CU5,AB5):shapely.prepare(g)
CZ=shapely.union_all([LineString([s[0],s[1]]).buffer(s[4],quad_segs=3) for s in SG],grid_size=.02).buffer(.3).buffer(-.3).intersection(TOD);BO=TOD.difference(CZ)
bocas=np.array([l.interpolate(.5,normalized=True).coords[0] for l in ls(CUB.boundary.intersection(TOD.buffer(-.3)))]) if not CUB.is_empty else np.zeros((0,2));KB=cKDTree(bocas) if len(bocas) else None;print('bocas',len(bocas))
def luzn(x,y,z):
    """cuánta luz de día llega: 1 fuera; en la zanja según lo honda; en lo tapado, según lo lejos que quede la boca"""
    x,y,z=map(np.ravel,(x,y,z));h=np.clip(alto(x,y)-z,0,8);a=np.clip(1-h*.075,.55,.98);c=shapely.contains_xy(CU8,x,y)
    if KB is not None:d,_=KB.query(np.column_stack([x,y]));a=np.where(c,.06+.42*np.exp(-d/5.),a)
    return a
S=defaultdict(list);W=defaultdict(list)       # tesela -> triángulos (P,N,color,capa,luz)  /  muros
def mete(P3,N3,c,la,lz):
    P3=np.asarray(P3,float)
    if not len(P3):return
    ce=P3[...,:2].mean(1);i=np.floor(ce/TA).astype(int);N3=np.broadcast_to(np.asarray(N3,float),(len(P3),3));lz=np.broadcast_to(lz,P3.shape[:2])
    for k in np.unique(i,axis=0):
        m=(i==k).all(1);S[tuple(int(q) for q in k)].append((P3[m],N3[m],c,la,lz[m]))
def llano(g,f,c,la,arriba=True,e=4.):
    for q in pg(g):
        x0,y0,x1,y1=q.bounds;xx,yy=np.meshgrid(np.arange(math.floor(x0/e)*e,x1,e),np.arange(math.floor(y0/e)*e,y1,e));ce=shapely.box(xx.ravel(),yy.ravel(),xx.ravel()+e,yy.ravel()+e);shapely.prepare(q);ce=ce[shapely.intersects(q,ce)];de=shapely.contains(q,ce);r=list(ce[de])
        # cada trozo se corta contra la parte de cerca, no contra el paso entero
        B_=defaultdict(list)
        for c_,(x_,y_) in zip(ce[~de],shapely.get_coordinates(shapely.centroid(ce[~de]))):B_[int(x_//64),int(y_//64)].append(c_)
        for (i_,j_),L_ in B_.items():
            loc=q.intersection(box(i_*64-5,j_*64-5,i_*64+69,j_*64+69))
            for g_ in shapely.intersection(loc,np.array(L_,object)):r+=pg(g_)
        if not r:continue
        t=shapely.get_coordinates(shapely.constrained_delaunay_triangles(np.array(r,object))).reshape(-1,4,2)[:,:3];x,y=t[...,0].ravel(),t[...,1].ravel();z=f(x,y);lz=luzn(x,y,zt(x,y)).reshape(-1,3)
        P3=np.column_stack([x,y,z]).reshape(-1,3,3);mete(P3,(0,0,1. if arriba else -1.),c,la,lz)
def pared(a,b,z0a,z0b,z1a,z1b,n,c,la,la_,lb_):
    """rectángulos en pie entre a y b"""
    p=lambda q,z:np.column_stack([q,z]);A,B,C,D=p(a,z0a),p(b,z0b),p(b,z1b),p(a,z1a);P3=np.stack([np.stack([A,B,C],1),np.stack([A,C,D],1)],1).reshape(-1,3,3);L=np.stack([np.stack([la_,lb_,lb_],1),np.stack([la_,lb_,la_],1)],1).reshape(-1,3)
    n3=np.column_stack([n,np.zeros(len(n))]);n3=np.repeat(n3,2,0);ok=np.linalg.norm(np.cross(P3[:,1]-P3[:,0],P3[:,2]-P3[:,0]),axis=1)>.004;i=ce=None
    for k in np.flatnonzero(ok)[:0]:pass
    ce=P3[...,:2].mean(1);t=np.floor(ce/TA).astype(int)
    for k in np.unique(t[ok],axis=0) if ok.any() else []:
        m=(t==k).all(1)&ok;S[tuple(int(q) for q in k)].append((P3[m],n3[m],c,la,L[m]))
def trozos(l,e=3.):
    c=np.array(l.coords);A,B=[],[]
    for p,q in zip(c,c[1:]):
        L=math.dist(p,q)
        if L<.03:continue
        n=max(1,math.ceil(L/e));t=np.linspace(0,1,n+1)[:,None];r=p*(1-t)+q*t;A.append(r[:-1]);B.append(r[1:])
    return (np.concatenate(A),np.concatenate(B)) if A else (np.zeros((0,2)),)*2
def norm(a,b,dentro_):
    d=b-a;d/=np.linalg.norm(d,axis=1,keepdims=True);n=np.stack([d[:,1],-d[:,0]],1);m=(a+b)/2;f=~shapely.contains_xy(dentro_,*(m+n*.05).T);n[f]*=-1;return n
HOR=(.43,.42,.395);PRE=(.52,.51,.48);ASF=(.115,.115,.12)
llano(CZ,zt,ASF,0);llano(BO,lambda x,y:zt(x,y)+.15,(.30,.295,.28),6)
# bordillo
for l in ls(CZ.boundary.difference(TOD.boundary.buffer(.06))):
    a,b=trozos(l);n=norm(a,b,CZ)
    if len(a):za,zb=zt(*a.T),zt(*b.T);pared(a,b,za-.02,zb-.02,za+.15,zb+.15,n,(.44,.43,.40),6,luzn(*a.T,za),luzn(*b.T,zb))
llano(CUB,techo,(.40,.395,.375),8,False)
mur=0;KFI=cKDTree([q[0] for q in ZJ['fin']]);HFI=np.array([q[1] for q in ZJ['fin']])
for l in ls(TOD.boundary):
    a,b=trozos(l);n=norm(a,b,TOD);m=(a+b)/2;za,zb=zt(*(a+n*.02).T),zt(*(b+n*.02).T);fa,fb=alto(*a.T),alto(*b.T);cu=shapely.contains_xy(CU3,*(m+n*.1).T);h=np.minimum(fa-za,fb-zb)
    if len(a)>4:                                 # la coronación sigue una línea suave aunque el terreno ondule
        cer=l.is_closed;t=np.maximum(fa,za);k=5;pad=np.r_[t[-k:],t,t[:k]] if cer else np.r_[[t[0]]*k,t,[t[-1]]*k];mx=np.array([pad[i:i+2*k+1].mean() for i in range(len(t))]);sua=np.maximum(mx,t-.0);sg_=np.r_[sua[1:],sua[0] if cer else fb[-1]]
        lib=~cu;Fa=np.where(lib&(h>.75),sua,t);Fb=np.where(lib&(h>.75),sg_,np.maximum(fb,zb))
    else:Fa,Fb=np.maximum(fa,za),np.maximum(fb,zb)
    fin=~cu&(h<.28)                             # donde la rampa llega arriba no hay muro
    if len(a):                                    # el remate de la rampa cruza la calle: ahí nunca hay muro
        dd_,jj=KFI.query(m);fin|=~cu&(dd_<HFI[jj]-.05)
    # tapado: hasta el techo
    k=cu;pared(a[k],b[k],za[k]-.1,zb[k]-.1,techo(*(a[k]+n[k]*.02).T,za[k]),techo(*(b[k]+n[k]*.02).T,zb[k]),n[k],HOR,8,luzn(*(a[k]+n[k]*.12).T,za[k]),luzn(*(b[k]+n[k]*.12).T,zb[k]))
    k=~cu&~fin;alt_=np.where(h>.75,.95,.16)
    if k.any():
        a_,b_,n_,ta,tb=a[k],b[k],n[k],Fa[k]+alt_[k],Fb[k]+alt_[k];o=-n_*.28;la_,lb_=luzn(*a_.T,za[k]),luzn(*b_.T,zb[k]);u=np.ones(len(a_))
        pared(a_,b_,za[k]-.1,zb[k]-.1,fa[k]-.02,fb[k]-.02,n_,HOR,8,la_,np.maximum(lb_,.0));pared(a_,b_,fa[k]-.02,fb[k]-.02,ta,tb,n_,PRE,8,u*.98,u*.98)
        pared(a_+o,b_+o,fa[k]-.4,fb[k]-.4,ta,tb,-n_,PRE,8,u,u)
        p=lambda q,z:np.column_stack([q,z]);P3=np.stack([np.stack([p(a_,ta),p(b_,tb),p(b_+o,tb)],1),np.stack([p(a_,ta),p(b_+o,tb),p(a_+o,ta)],1)],1).reshape(-1,3,3);mete(P3,(0,0,1.),PRE,6,1.)
    # choque
    for i in np.flatnonzero(~fin):
        c=m[i]-n[i]*.15;d=b[i]-a[i];L=np.linalg.norm(d);t=tuple(int(q) for q in np.floor(c/TA));W[t].append((*c,L/2,math.atan2(d[1],d[0]),min(za[i],zb[i])-ZB-.5,(max(fa[i],fb[i])+alt_[i] if not cu[i] else min(za[i],zb[i])+4.)-ZB));mur+=1
# bocas: dintel desde el techo hasta el pretil de arriba
for l in ls(CUB.boundary.intersection(TOD.buffer(-.02))):
    a,b=trozos(l,4.);n=norm(a,b,ABI);
    if not len(a):continue
    m=(a+b)/2;ok=shapely.contains_xy(AB5,*(m+n*.15).T);a,b,n=a[ok],b[ok],n[ok]
    if not len(a):continue
    ca,cb=techo(*a.T),techo(*b.T);fa,fb=alto(*a.T),alto(*b.T);ta,tb=np.maximum(fa+.95,ca+.6),np.maximum(fb+.95,cb+.6);u=np.ones(len(a));o=-n*.3
    pared(a,b,ca-.02,cb-.02,ta,tb,n,PRE,8,u*.8,u*.8);pared(a+o,b+o,fa-.4,fb-.4,ta,tb,-n,PRE,6,u,u);p=lambda q,z:np.column_stack([q,z]);P3=np.stack([np.stack([p(a,ta),p(b,tb),p(b+o,tb)],1),np.stack([p(a,ta),p(b+o,tb),p(a+o,ta)],1)],1).reshape(-1,3,3);mete(P3,(0,0,1.),PRE,6,1.)
    for i in range(len(a)):
        c=(a[i]+b[i])/2-n[i]*.15;d=b[i]-a[i];W[tuple(int(q) for q in np.floor(c/TA))].append((*c,np.linalg.norm(d)/2,math.atan2(d[1],d[0]),min(ca[i],cb[i])-ZB,max(ta[i],tb[i])-ZB))
# pilares en la mediana de lo tapado
TS_=shapely.STRtree([LineString([q[0],q[1]]) for q in SG]);pil=[]
for i,q in enumerate(SG):
    m=(q[0]+q[1])/2
    if q[5] in ZJ['gar'] or not shapely.contains_xy(CU5,*m):continue
    u=(q[1]-q[0])/max(np.linalg.norm(q[1]-q[0]),1e-3)
    for j in TS_.query(Point(m),predicate='dwithin',distance=q[4]*2+5.):
        o=SG[j]
        if o[5]==q[5] or i>j:continue
        w=(o[1]-o[0])/max(np.linalg.norm(o[1]-o[0]),1e-3);d=(o[0]+o[1])/2-m;la=abs(d[0]*u[1]-d[1]*u[0])
        if abs(u@w)<.96 or abs(d@u)>1.6 or la-q[4]-o[4]<1.0:continue
        nn=np.array([u[1],-u[0]])*np.sign(d@np.array([u[1],-u[0]]));c=m+nn*(q[4]+(la-q[4]-o[4])/2)
        if shapely.contains_xy(CU5,*c) and all(math.dist(c,x)>6.5 for x in pil):
            pil.append(c);z=float(zt(*c)[0]);t=float(techo(*c)[0]);e=[c+u*x*.32+nn*y*.24 for x,y in((-1,-1),(1,-1),(1,1),(-1,1))];lz=float(luzn(*c,z)[0])
            for a_,b_ in zip(e,e[1:]+e[:1]):
                a_,b_=a_[None],b_[None];dd=(b_-a_)[0];n_=np.array([[dd[1],-dd[0]]])/np.linalg.norm(dd);n_*=np.sign(((a_+b_)[0]/2-c)@n_[0]);pared(a_,b_,np.array([z]),np.array([z]),np.array([t]),np.array([t]),n_,PRE,8,np.array([lz]),np.array([lz]))
            W[tuple(int(x) for x in np.floor(c/TA))].append((*c,.32,math.atan2(u[1],u[0]),z-ZB-.5,z-ZB+4.))
print('pilares',len(pil))
# luces del techo cada 7 m, a los dos lados
nl=0
for s in SG:
    if s[5] in ZJ['gar'] or not shapely.contains_xy(CUB,*((s[0]+s[1])/2)):continue
    L=np.linalg.norm(s[1]-s[0]);u=(s[1]-s[0])/max(L,1e-3);v=np.array([u[1],-u[0]]);m=(s[0]+s[1])/2
    if int((m@u)//3)%3:continue
    for q in(-1,1):
        c=m+v*q*s[4]*.62
        if not shapely.contains_xy(CU5,*c):continue
        z=float(techo(*c)[0])-.03;e=[c+u*x*.75+v*y*.11 for x,y in((-1,-1),(1,-1),(1,1),(-1,1))];mete([[[*e[0],z],[*e[1],z],[*e[2],z]],[[*e[0],z],[*e[2],z],[*e[3],z]]],(0,0,-1.),(1.,.95,.82),11,1.);nl+=1
print('triángulos',sum(len(q[0]) for L in S.values() for q in L),'muros',mur,'luces',nl);pickle.dump((dict(S),dict(W)),open('zanja_malla.pkl','wb'))
