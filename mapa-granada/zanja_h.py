"""Altura de la calle hundida, y qué queda dentro."""
from edif_h import *
ZJ=pickle.load(open('zanjas.pkl','rb'));SG=ZJ['seg'];_T=shapely.STRtree([LineString([s[0],s[1]]) for s in SG]);_A=np.array([s[0] for s in SG]);_B=np.array([s[1] for s in SG]);_za=np.array([s[2] for s in SG]);_zb=np.array([s[3] for s in SG]);_h=np.array([s[4] for s in SG])
ABI,CUB,TOD=ZJ['ABI'],ZJ['CUB'],ZJ['TOD']
for g in(ABI,CUB,TOD):shapely.prepare(g)
def zt(x,y):
    x=np.atleast_1d(np.asarray(x,float)).ravel();y=np.atleast_1d(np.asarray(y,float)).ravel()
    if not len(x):return np.zeros(0)
    # media de los tramos más cercanos: junta bien dos calzadas pegadas
    p=np.column_stack([x,y]);z=np.zeros(len(p));w=np.zeros(len(p));i,j=_T.query(shapely.points(p),predicate='dwithin',distance=11.)
    d=_B[j]-_A[j];t=np.clip(((p[i]-_A[j])*d).sum(1)/np.maximum((d*d).sum(1),1e-6),0,1);q=np.hypot(*(p[i]-_A[j]-d*t[:,None]).T);k=1/(.35+np.maximum(0,q-_h[j]*.0))**4;np.add.at(z,i,k*(_za[j]*(1-t)+_zb[j]*t));np.add.at(w,i,k);f=w==0
    if f.any():
        n=_T.nearest(shapely.points(p[f]));z[f]=_za[n];w[f]=1
    return z/w
def en_abi(x,y):return shapely.contains_xy(ABI,x,y)
def en_tod(x,y):return shapely.contains_xy(TOD,x,y)
def techo(x,y,z=None):
    z=zt(x,y) if z is None else z;return z+np.clip(alto(x,y)-z-.55,2.5,5.2)
