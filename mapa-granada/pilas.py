from PIL import Image;import numpy as np
T='/home/claude/game/tex/'
Q=['clean_asphalt','square_concrete_pavers','cobblestone_floor_08','CESPED','raked_dirt','clay_roof_tiles_02','concrete_floor_worn_001','old_sandstone_02','white_plaster_02','red_brick_03']
G={0:1,1:.75,6:1,8:.85,4:.45}                  # cuánto se le quita el color
lum=lambda a:a@np.array([.2126,.7152,.0722])
def ab(q,s):
    f=f'/home/claude/build/ciudad/leafy_grass_{s}.jpg' if q=='CESPED' else f'tex/{q}_{s}.jpg';return np.asarray(Image.open(f).convert('RGB').resize((1024,1024),Image.LANCZOS)).astype(float)/255
D,N,A=[],[],[]
for i,q in enumerate(Q):
    d=ab(q,'diff')**2.2;g=lum(d)[...,None];d=d*(1-G.get(i,0))+g*G.get(i,0)
    m=lum(d).mean()
    if i in(0,1,6,8):d=.5+(d/m*.5-.5)*(.9 if i else 1.4)      # neutras: el tinte manda
    elif i==9:d=d/m*.42
    elif i==5:d=d*(.55)+g*.45;d=d/lum(d).mean()*.33
    elif i==2:d=d/m*.40
    elif i==7:d=d/m*.42
    elif i==4:d=d/m*.36
    elif i==3:d=d/m*.24
    D.append(np.clip(d,0,1)**(1/2.2));N.append(ab(q,'nor'));A.append(ab(q,'arm'))
for n,L in(('diff',D),('nor',N),('arm',A)):Image.fromarray((np.concatenate(L)*255).astype(np.uint8)).save(T+f'gr_pila_{n}.png')
c=[];n=[]
r=lambda i,q:np.asarray(Image.open(f'bays/{i}_{q}.png').convert('RGB')).astype(float)/255
for i in range(24):
    im=np.asarray(Image.open(f'bays/{i}_col.png'));co=r(i,'col')**(1/2.2);ma=r(i,'masc');no=r(i,'nor');ao=r(i,'ao')[...,0]
    if i==0:print(co.max(),ma.max(),ma[...,1].max(),no.mean((0,1)),ao.mean())
    c.append(np.dstack([co*(1-ma[...,:1])+.5*ma[...,:1],ma[...,0]]));n.append(np.dstack([no[...,0],no[...,2],ao,ma[...,1]]))
np.save('/tmp/c.npy',np.array(c)[:, ::64, ::64])
Image.fromarray((np.clip(np.concatenate(c),0,1)*255).astype(np.uint8)).save(T+'gr_fach_c.png');Image.fromarray((np.clip(np.concatenate(n),0,1)*255).astype(np.uint8)).save(T+'gr_fach_n.png')
