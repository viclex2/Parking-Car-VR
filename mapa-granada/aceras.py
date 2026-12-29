"""Recorridos de los peatones: una vuelta por la acera de cada manzana, y los pasos de cebra que las unen."""
from edif_h import *
from scipy.spatial import cKDTree
V,_=pickle.load(open('vias.pkl','rb'));SP,ZON,BAN=pickle.load(open('plazas.pkl','rb'));VOL=pickle.load(open('vol.pkl','rb'));CR=pickle.load(open('pasos.pkl','rb'));D,SEM,U,TR,gr,radio=pickle.load(open('carriles.pkl','rb'));URB=pickle.load(open('urb.pkl','rb'))
B=[LineString([P[k] for k in v['n']]).buffer(v['hw'],quad_segs=2) for v in V if not v['tun'] and not v['pue'] and v['h']!='service']+BAN+[z[0] for z in ZON if z[1]==0]
G=shapely.union_all(B,grid_size=.05);G=G.buffer(2.4,quad_segs=2).buffer(-1.35,quad_segs=2);print('unido')
ED=[s[0] for s in VOL];T=shapely.STRtree(ED);A=[];shapely.prepare(URB)
for g in (G.geoms if hasattr(G,'geoms') else [G]):
    for r in g.interiors:
        q=Polygon(r).simplify(.25)
        if q.area<220 or not URB.contains(q.centroid) or q.length>2600:continue
        l=q.exterior;m=sum(l.intersection(ED[k]).length for k in T.query(l,predicate='intersects'))
        if m>.10*l.length:continue
        n=max(8,int(l.length/3.));A.append(np.array([l.interpolate(i/n,normalized=True).coords[0] for i in range(n)]))
print('manzanas',len(A),'puntos',sum(map(len,A)))
pt=np.concatenate(A);ow=np.concatenate([np.full(len(a),i) for i,a in enumerate(A)]);ix=np.concatenate([np.arange(len(a)) for a in A]);K=cKDTree(pt);X=[]
# semáforo de cada paso: el del carril que lo cruza
via=[c for c in D if c.get('sem')];fin=np.array([c['p'][-1] for c in via]);KF=cKDTree(fin)
for m,u,e,l,k,a,b in CR:
    a,b=m-u*(l/2+1.),m+u*(l/2+1.);da,ia=K.query(a);db,ib=K.query(b)
    if da>5 or db>5 or ow[ia]==ow[ib]:continue
    s=None;d,i=KF.query(m)
    if d<13:
        c=via[i];q=c['p'][-1]-c['p'][-2];q/=np.linalg.norm(q)
        if abs(q@u)<.5:s=[*c['sem'],c['fase']]
    X.append({'c':m,'d':u,'a':[int(ow[ia]),int(ix[ia])],'b':[int(ow[ib]),int(ix[ib])],'sem':s})
print('cruces unidos',len(X),'con semáforo',sum(x['sem'] is not None for x in X))
pickle.dump((A,X),open('aceras.pkl','wb'))
