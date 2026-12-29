import pickle,numpy as np,shapely,collections
from shapely.geometry import *
from pyproj import Transformer
N,W,R=pickle.load(open('osm.pkl','rb'))
T=Transformer.from_crs(4326,25830,always_xy=True);ox,oy=map(int,open('origen.txt').read().split())
ks=list(N);xy=np.array(T.transform([N[k][0] for k in ks],[N[k][1] for k in ks])).T-(ox,oy);P={k:tuple(q) for k,q in zip(ks,xy)};del xy
def linea(ns):return [P[n] for n in ns if n in P]
VIAS={'motorway','motorway_link','trunk','trunk_link','primary','primary_link','secondary','secondary_link','tertiary','tertiary_link','residential','living_street','unclassified','service'}
LIM=(-10000,-3750,3400,3880)
def dentro(x,y):return np.where(np.asarray(x)<-3650,(np.asarray(y)>-2600)&(np.asarray(y)<2800),(np.asarray(y)>LIM[1])&(np.asarray(y)<LIM[3]))&(np.asarray(x)>LIM[0])&(np.asarray(x)<LIM[2])
