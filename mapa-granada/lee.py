import xml.etree.ElementTree as E,glob,pickle,collections
N={};W={};R={}
for f in sorted(glob.glob('osm/*.osm')):
    for e in E.parse(f).getroot():
        t={k.get('k'):k.get('v') for k in e.iter('tag')}
        i=int(e.get('id',0))
        if e.tag=='node':N[i]=(float(e.get('lon')),float(e.get('lat')),t)
        elif e.tag=='way':W[i]=([int(n.get('ref')) for n in e.iter('nd')],t)
        elif e.tag=='relation':R[i]=([(m.get('type'),int(m.get('ref')),m.get('role')) for m in e.iter('member')],t)
pickle.dump((N,W,R),open('osm.pkl','wb'))
print(len(N),len(W),len(R))
C=collections.Counter(t.get('highway') for _,t in W.values());print(C.most_common(40))
B=[t for _,t in W.values() if 'building' in t or 'building:part' in t];print('edif',len(B),'con plantas',sum('building:levels' in t for t in B),'altura',sum('height' in t for t in B))
print(collections.Counter(t.get('building') or 'part:'+t.get('building:part','') for t in B).most_common(25))
print('amenity',collections.Counter(t.get('amenity') for _,t in W.values()).most_common(15));print('landuse',collections.Counter(t.get('landuse') for _,t in W.values()).most_common(20));print('natural',collections.Counter(t.get('natural') or t.get('waterway') for _,t in W.values()).most_common(12))
print('nodos',collections.Counter((k,v) for *_,t in N.values() for k,v in t.items() if k in('highway','natural','crossing','barrier')).most_common(20))
print('lanes',collections.Counter(t.get('lanes') for _,t in W.values() if t.get('highway') in('primary','secondary','tertiary','residential')).most_common(8),collections.Counter(k for _,t in W.values() if t.get('highway') for k in t if 'parking' in k).most_common(10))
