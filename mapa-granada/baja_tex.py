import json,subprocess,sys,os
def j(u):return json.loads(subprocess.run(['curl','-sSL','-m','60',u],capture_output=True,text=True).stdout)
for a in sys.argv[1:]:
    d=j('https://api.polyhaven.com/files/'+a)
    for k,s in(('Diffuse','diff'),('nor_gl','nor'),('arm','arm')):
        if k not in d:print(a,'sin',k,list(d));continue
        f=f'{a}_{s}.jpg'
        if not os.path.exists(f):subprocess.run(['curl','-sSL','-m','90','-o',f,d[k]['1k']['jpg']['url']])
