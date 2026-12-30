"""Qué dice la foto aérea: color del suelo, tejados, árboles y piscinas."""
from base import *
import math
from scipy.ndimage import gaussian_filter,distance_transform_edt,binary_opening,binary_erosion,maximum_filter,label,find_objects,uniform_filter
from PIL import Image,ImageDraw
A=np.load('foto1m.npy');OX,OY=-10240,4096;H,W_=A.shape[:2]
lin=(np.arange(256)/255.);lin=np.where(lin<=.04045,lin/12.92,((lin+.055)/1.055)**2.4).astype(np.float32)
VOL=pickle.load(open('vol.pkl','rb'));_t=pickle.load(open('zanjas.pkl','rb'))['TOD'];shapely.prepare(_t);n0_=len(VOL);VOL=[s for s in VOL if not(_t.intersects(s[0]) and _t.intersection(s[0]).area>.12*s[0].area)];pickle.dump(VOL,open('vol.pkl','wb'));print('edificios sobre zanjas quitados',n0_-len(VOL));V,_=pickle.load(open('vias.pkl','rb'))
def masc(L):
    im=Image.new('L',(W_,H),0);D=ImageDraw.Draw(im)
    for g in L:
        for q in getattr(g,'geoms',[g]):
            if q.geom_type=='Polygon':D.polygon([(x-OX,OY-y) for x,y in q.exterior.coords],fill=1)
    return np.array(im)>0
EDI=masc([s[0].buffer(1.) for s in VOL])
im=Image.new('L',(W_,H),0);D=ImageDraw.Draw(im)
for v in V:
    if v['tun']:continue
    D.line([(x-OX,OY-y) for x,y in(P[n] for n in v['n'])],fill=1,width=max(2,int(round(v['hw']*2+1))))
CAL=np.array(im)>0
def pols(f):
    L=[]
    for ns,t in W.values():
        if len(ns)>3 and ns[0]==ns[-1] and f(t):
            l=linea(ns)
            if len(l)>3:
                p=Polygon(l);L.append(p if p.is_valid else p.buffer(0))
    return L
cult=masc(pols(lambda t:t.get('landuse') in('farmland','meadow','farmyard','plant_nursery') or t.get('leisure')=='pitch' or t.get('landuse')=='greenhouse_horticulture'))
SC=np.zeros((H//2,W_//2,3),np.float16);PIM=np.zeros((H,W_),bool);cy,cx,cr,VARS=[],[],[],[];TI=1728;SO=64
for x0 in range(0,W_,TI):
    a0,a1=max(0,x0-SO),min(W_,x0+TI+SO);sl=np.s_[:,a0:a1];q0,q1=x0-a0,min(x0+TI,W_)-a0
    R,G,B=[lin[A[:,a0:a1,k]] for k in range(3)];lum=.3*R+.59*G+.11*B;ED=EDI[sl];CA=CAL[sl]
    # color del suelo a 2 m, sin calles, casas ni sombras negras
    w=((~ED)&(~CA)&(lum>.02)).astype(np.float32);s=3.;h=np.s_[::2,q0:q1:2];sw=gaussian_filter(w,s)[h];s2=gaussian_filter(w,14.)[h];k=np.clip(sw/.25,0,1)
    for n_,c in enumerate((R,G,B)):SC[:,x0//2:(x0+q1-q0)//2,n_]=(gaussian_filter(c*w,s)[h]/np.maximum(sw,1e-4))*k+(gaussian_filter(c*w,14.)[h]/np.maximum(s2,1e-4))*(1-k)
    del w,sw,s2
    ex=(G-R)/(lum+.02);eb=(G-B)/(lum+.02);veg=((ex>.03)&(eb>.10)&(lum<.16)&(lum>.008))|((ex>.10)&(lum<.22)&(eb>.1));del ex,eb
    v2=binary_opening(veg&~ED&~binary_erosion(CA,iterations=1),iterations=1);g=gaussian_filter(v2.astype(np.float32),1.4);var=np.sqrt(np.maximum(gaussian_filter(lum**2,3.)-gaussian_filter(lum,3.)**2,0));d=distance_transform_edt(v2).astype(np.float32)
    grande=binary_erosion(v2,iterations=7);grande=distance_transform_edt(~grande)<10 if grande.any() else grande;v3=binary_erosion(v2,iterations=2).astype(np.float32);var=gaussian_filter(np.abs(lum-gaussian_filter(lum,1.2))*v3,6.)/np.maximum(gaussian_filter(v3,6.),1e-3)
    pk=(g==maximum_filter(g,size=5))&(g>.42)&v2&~(grande&(var<.0042))&~(cult[sl]&(d<1.6));VARS.append(np.percentile(var[grande],[10,30,50,70,90]).round(4) if grande.any() else 0);y,x=np.nonzero(pk);m=(x>=q0)&(x<q1);cy.append(y[m]);cx.append(x[m]+a0);cr.append(np.clip(d[y[m],x[m]]+.6,1.2,5.))
    PIM[:,x0:x0+q1-q0]=binary_opening((B>R*1.45)&(B>G*.98)&(lum>.12)&~ED)[:,q0:q1]
np.save('suelo_color.npy',SC);del SC,R,G,B,lum,veg,v2,g,var,d,grande,pk
y,x,r=map(np.concatenate,(cy,cx,cr));o=np.argsort(-r,kind='stable');y,x,r=y[o],x[o],r[o]
from scipy.spatial import cKDTree
pt=np.column_stack([x+OX+.5,OY-y-.5]);ok=np.ones(len(pt),bool);K=cKDTree(pt)
for i in range(len(pt)):
    if ok[i]:
        for j in K.query_ball_point(pt[i],max(2.6,min(6.5,r[i]*1.75))):
            if j>i:ok[j]=False
AR=np.column_stack([pt,r])[ok];i=dentro(AR[:,0],AR[:,1]);AR=AR[i];print('var',VARS);print('árboles vistos',len(AR),'radio',np.percentile(AR[:,2],[10,50,90]))
np.save('arboles_foto.npy',AR.astype(np.float32))
# ---- piscinas
lb,n=label(PIM);PIS=[]
for k,s in enumerate(find_objects(lb),1):
    m=lb[s]==k;a=m.sum()
    if not 13<a<900:continue
    yy,xx=np.nonzero(m);h=shapely.MultiPoint(np.column_stack([xx+s[1].start+OX+.5,OY-yy-s[0].start-.5])).minimum_rotated_rectangle
    if h.geom_type!='Polygon' or a<.55*(h.area+math.sqrt(h.area)*1.):continue
    q=np.array(h.exterior.coords);l=sorted((math.dist(q[0],q[1])+1,math.dist(q[1],q[2])+1))
    if l[0]<1.8 or l[1]/l[0]>5:continue
    PIS.append(h.buffer(.5,join_style=2))
print('piscinas',len(PIS));pickle.dump(PIS,open('piscinas.pkl','wb'))
# ---- tejados: color mediano de cada volumen
T=[];
for s in VOL:
    p=s[0].buffer(-.8);p=p if not p.is_empty else s[0];x0,y0,x1,y1=[int(q) for q in p.bounds];a,b=max(0,x0-OX),max(0,OY-y1-1);c,e=min(W_,x1-OX+2),min(H,OY-y0+1)
    if c-a<1 or e-b<1:T.append((.2,.2,.2));continue
    m=Image.new('L',(c-a,e-b),0);ImageDraw.Draw(m).polygon([(x-OX-a-.5,OY-y-b-.5) for x,y in (p.exterior if p.geom_type=='Polygon' else max(p.geoms,key=lambda q:q.area).exterior).coords],fill=1);m=np.array(m)>0;q=A[b:e,a:c][m]
    if not len(q):T.append((.2,.2,.2));continue
    q=lin[q];l=q@[.3,.59,.11];q=q[l>=np.percentile(l,40)];T.append(tuple(np.median(q,0)))
T=np.array(T,np.float32);np.save('tejado_color.npy',T);ro=T[:,0]/(T[:,2]+.01);print('tejados',np.percentile(ro,[5,25,50,75,95]),'rojizos',(ro>1.7).mean())
if 1:
    def ver(x,y,r,f):
        a,b=int(x-r-OX),int(OY-y-r);o=A[b:b+2*r,a:a+2*r].copy();im=Image.fromarray(o).resize((900,900));D=ImageDraw.Draw(im);k=450/r
        for X,Y,q in AR[(abs(AR[:,0]-x)<r)&(abs(AR[:,1]-y)<r)]:D.ellipse([(X-q-x+r)*k,(y+r-Y-q)*k,(X+q-x+r)*k,(y+r-Y+q)*k],outline=(255,0,0))
        for h in PIS:
            c=h.centroid
            if abs(c.x-x)<r and abs(c.y-y)<r:D.polygon([((u-x+r)*k,(y+r-v)*k) for u,v in h.exterior.coords],outline=(255,255,0))
        for i,s in enumerate(VOL):
            c=s[0].centroid
            if abs(c.x-x)<r and abs(c.y-y)<r:D.line([((u-x+r)*k,(y+r-v)*k) for u,v in s[0].exterior.coords],fill=(0,255,255) if ro[i]>1.7 else (255,255,255))
        im.save(f)
    ver(-8488,-36,150,'/tmp/f1.jpg');ver(-3150,2950,170,'/tmp/f2.jpg');ver(60,-1700,200,'/tmp/f3.jpg')
