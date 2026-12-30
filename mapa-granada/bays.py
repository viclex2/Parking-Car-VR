"""Huecos de fachada (3x3 m) modelados y pasados a textura: color+máscara de pared, normal+sombra+brillo."""
import bpy,math,numpy as np,random,os,sys
R=512;OUT='bays';os.makedirs(OUT,exist_ok=True)
def limpia():
    bpy.ops.wm.read_factory_settings(use_empty=True)
MAT={}
def mat(n,c,g=0.,pared=False):
    if n in MAT:return MAT[n]
    m=bpy.data.materials.new(n);m['c']=c;m['g']=g;m['p']=pared;MAT[n]=m;return m
def caja(x0,x1,y0,y1,z0,z1,m):
    me=bpy.data.meshes.new('b');v=[(x,y,z) for x in(x0,x1) for y in(y0,y1) for z in(z0,z1)]
    f=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)];me.from_pydata(v,[],f);me.materials.append(m);o=bpy.data.objects.new('b',me);bpy.context.scene.collection.objects.link(o);return o
def cil(x,y,z0,z1,r,m,hor=False):
    bpy.ops.mesh.primitive_cylinder_add(vertices=8,radius=r,depth=abs(z1-z0),location=(x,y,(z0+z1)/2) if not hor else ((z0+z1)/2,y,x),rotation=(0,0,0) if not hor else (0,math.pi/2,0));o=bpy.context.object;o.data.materials.append(m);return o
# x a lo largo, z altura, y hacia dentro (+). Cara de la pared en y=0
def pared(huecos,arco=False):
    """pared con huecos rectangulares [(x0,x1,z0,z1)], con el grueso de la jamba"""
    W=mat('pared',(1,1,1),0,True);xs=sorted({0,3,*[h[0] for h in huecos],*[h[1] for h in huecos]});zs=sorted({0,3,*[h[2] for h in huecos],*[h[3] for h in huecos]})
    for a,b in zip(xs,xs[1:]):
        for c,d in zip(zs,zs[1:]):
            if any(h[0]<=a and b<=h[1] and h[2]<=c and d<=h[3] for h in huecos):continue
            caja(a-(a==0),b+(b==3),0,.32,c-(c==0),d+(d==3),W)
ALU=(.62,.62,.60);PVC=(.80,.80,.78);MAD=(.105,.045,.018);VID=(.035,.045,.05);HIE=(.018,.02,.02);PER=(.62,.60,.54);CORT=(.42,.40,.36)
def ventana(x0,x1,z0,z1,y=.2,marco=PVC,hojas=2,per=0.,cort=.0,nm='pvc'):
    m=mat('m_'+nm,marco,.25);g=mat('vidrio',VID,1.);w=.055
    caja(x0,x1,y+.03,y+.05,z0,z1,g)
    for a in np.linspace(x0,x1,hojas+1):caja(max(x0,a-w/2),min(x1,a+w/2),y-.02,y+.04,z0,z1,m)
    for a in(z0,z1-w):caja(x0,x1,y-.02,y+.04,a,a+w,m)
    if cort:
        c=mat('cortina',CORT,.0);k=(x1-x0)*cort
        caja(x0+w,x0+k,y+.021,y+.031,z0+w,z1-w,c);caja(x1-k,x1-w,y+.021,y+.031,z0+w,z1-w,c)
    if per>0:
        p=mat('persiana',PER,.12);h=(z1-z0)*per;n=int(h/.055)
        for i in range(n):caja(x0,x1,y-.05,y-.03,z1-(i+1)*.055+.006,z1-i*.055,p)
        caja(x0,x1,y-.028,y-.02,z1-h,z1,mat('per_f',tuple(c*.5 for c in PER)))
def alfeizar(x0,x1,z):caja(x0-.06,x1+.06,-.05,.2,z-.05,z,mat('piedra',(.52,.50,.45),.05))
def reja(x0,x1,z0,z1,y=-.04,paso=.12,m=None):
    m=m or mat('hierro',HIE,.3)
    for a in np.arange(x0,x1+.01,paso):cil(a,y,z0,z1,.009,m)
    for z in(z0,z1,(z0+z1)/2 if z1-z0>1.3 else z0):caja(x0,x1,y-.008,y+.008,z-.012,z+.012,m)
def persianas_madera(x0,x1,z0,z1,m,abiertas=True):
    # hojas de madera recogidas a los lados
    w=(x1-x0)/2
    for s,a in((-1,x0-w),(1,x1)):
        caja(a+.01,a+w-.01,-.045,-.005,z0,z1,m)
        n=int((z1-z0-.2)/.05)
        for i in range(n):caja(a+.06,a+w-.06,-.056,-.045,z0+.1+i*.05,z0+.1+i*.05+.028,m)
def balda(x0,x1,z,fondo=.35):caja(x0,x1,-.10,0,z-.10,z,mat('piedra',(.52,.50,.45),.05))
def b0():pared([])
def b1():h=(.75,2.25,1.0,2.35);pared([h]);ventana(*h,per=.45,cort=.3);alfeizar(.75,2.25,1.0)
def b2():h=(.75,2.25,1.0,2.35);pared([h]);ventana(*h,per=.96);alfeizar(.75,2.25,1.0)
def b3():h=(.65,2.35,.06,2.35);pared([h]);ventana(*h,per=.28,cort=.28,hojas=2);
def b4():
    h=(.95,2.05,.10,2.55);pared([h]);ventana(*h,marco=MAD,nm='mad',cort=.25);m=mat('madera',(.06,.10,.055),.15);persianas_madera(.95,2.05,.10,2.5,m)
    for q in((.80,.95),(2.05,2.20)):pass
    caja(.80,2.20,-.04,0,2.55,2.68,mat('piedra',(.52,.50,.45),.05))
def b5():h=(1.0,2.0,1.0,2.2);pared([h]);ventana(*h,marco=MAD,nm='mad',cort=.3);alfeizar(1.0,2.0,1.0);reja(1.0,2.0,1.0,2.2,y=-.05)
def b6():
    pared([(.0,3.,.95,2.75)]);W=mat('pared',(1,1,1),0,True);caja(-.5,3.5,1.35,1.5,0,3,W);caja(0,3,.3,1.4,2.75,2.8,W);caja(-1,-.0,0,1.4,0,3,W);g=(.5,2.5,.0,2.4);v0=(.45,2.55,0,2.35);
    m=mat('m_pvc',PVC,.25);caja(.45,2.55,1.30,1.34,0,2.35,mat('vidrio',VID,1.))
    for a in(.45,1.15,1.85,2.5):caja(a,a+.05,1.27,1.33,0,2.35,m)
    caja(.45,2.55,1.27,1.33,2.3,2.36,m);caja(-.02,3.02,-.03,.34,.95,1.0,mat('piedra',(.52,.50,.45),.05))
def b7():
    h=(.18,2.82,.12,2.35);pared([h,(.18,2.82,2.45,2.95)]);ventana(*h,y=.12,marco=(.05,.05,.055),nm='negro',hojas=3);caja(.18,2.82,.05,.10,2.45,2.95,mat('rotulo',(.10,.16,.24),.2))
    e=mat('interior',(.30,.25,.18),.2);caja(.4,1.0,.145,.148,.3,1.5,e);caja(1.2,1.8,.145,.148,.3,1.9,mat('interior2',(.22,.24,.26),.2));caja(2.0,2.6,.145,.148,.3,1.2,e)
def b8():
    h=(.18,2.82,.0,2.6);pared([h]);p=mat('chapa',(.34,.35,.36),.35)
    for i in range(26):caja(.18,2.82,.10+(.012 if i%2 else 0),.16,i*.1,i*.1+.1,p)
def b9():
    h=(.7,2.3,.0,2.55);pared([h]);ventana(.7,2.3,.0,2.55,marco=(.10,.075,.05),nm='bronce',hojas=2,y=.24);reja(.74,2.26,.1,2.0,y=.2,paso=.19,m=mat('laton',(.12,.09,.05),.3));caja(.7,2.3,-.02,.3,2.05,2.12,mat('laton',(.12,.09,.05),.3))
def b10():
    h=(.15,2.85,.0,2.4);pared([h]);p=mat('garaje',(.40,.38,.34),.2)
    for i in range(6):caja(.15,2.85,.16,.2,i*.4+.012,i*.4+.392,p)
    caja(.15,2.85,.2,.22,0,2.4,mat('oscuro',(.03,.03,.03)))
def b11():
    h=(.7,2.3,.0,2.7);pared([h]);m=mat('madera_o',MAD,.12);caja(.7,2.3,.18,.24,0,2.7,m)
    for i in range(2):
        for j in range(4):x=.78+i*.77;z=.15+j*.63;caja(x,x+.67,.15,.18,z,z+.5,m)
    caja(1.49,1.51,.14,.2,0,2.7,mat('oscuro',(.03,.03,.03)));p=mat('piedra',(.52,.50,.45),.05);caja(.5,.7,-.05,.1,0,2.72,p);caja(2.3,2.5,-.05,.1,0,2.72,p);caja(.5,2.5,-.06,.1,2.7,2.92,p)
def b12():h=(.95,2.05,.75,2.35);pared([h]);ventana(*h,marco=MAD,nm='mad',cort=.35);alfeizar(.95,2.05,.75);reja(.92,2.08,.72,2.38,y=-.10,paso=.11)
def b13():
    h=(1.1,1.9,.5,2.9);pared([h]);caja(1.1,1.9,.26,.3,.5,2.9,mat('vidrio',VID,1.));reja(1.1,1.9,.5,2.9,y=.24,paso=.2);p=mat('piedra',(.52,.50,.45),.05);caja(1.0,1.1,-.03,.1,.45,2.95,p);caja(1.9,2.0,-.03,.1,.45,2.95,p)
def b14():h=(0,3,1.7,2.5);pared([h]);ventana(0,3,1.7,2.5,marco=ALU,nm='alu',hojas=4)
def b15():h=(0,3,.35,2.75);pared([h]);ventana(0,3,.35,2.75,marco=(.09,.095,.10),nm='gris',hojas=3,y=.1);caja(0,3,-.02,.1,2.75,3.0,mat('gris2',(.20,.205,.21),.3))
TER=(.47,.20,.095);BLA=(.78,.78,.76)
def molde(x0,x1,z0,z1,w=.13,pie=True,c=TER,nm='molde'):
    """recerco de color alrededor del hueco"""
    m=mat(nm,c,.05);caja(x0-w,x1+w,-.05,.02,z1,z1+w,m);caja(x0-w-.05,x1+w+.05,-.07,.02,z1+w,z1+w+.05,m)
    if pie:caja(x0-w,x1+w,-.07,.02,z0-.09,z0,m)
    for a,b in((x0-w,x0),(x1,x1+w)):caja(a,b,-.05,.02,z1-.28,z1,m)
def reja2(x0,x1,z0,z1):
    """reja con barrotes, dos pletinas y adorno en el centro"""
    m=mat('hierro',HIE,.3)
    for a in np.arange(x0,x1+.01,(x1-x0)/round((x1-x0)/.115)):cil(a,-.10,z0,z1,.010,m)
    for z in(z0+.02,z0+.22,z1-.22,z1-.02):caja(x0-.02,x1+.02,-.112,-.088,z-.013,z+.013,m)
    c=(x0+x1)/2;h=(z0+z1)/2
    for k in range(10):
        a=k*math.pi/5;caja(c+math.cos(a)*.13-.018,c+math.cos(a)*.13+.018,-.115,-.09,h+math.sin(a)*.17-.018,h+math.sin(a)*.17+.018,m)
def b16():h=(.85,2.15,1.0,2.35);pared([h]);ventana(*h,per=.9,marco=BLA,nm='bla');molde(*h);reja2(.80,2.20,.93,2.40)
def b17():h=(.85,2.15,.10,2.30);pared([h]);ventana(*h,per=.55,marco=BLA,nm='bla',cort=.2);molde(*h,pie=False)
def arco(x0,x1,z0,z1,n=70):
    """arco: tapa las esquinas de arriba del hueco"""
    W=mat('pared',(1,1,1),0,True);c=(x0+x1)/2;r=(x1-x0)/2
    for i in range(n):
        a,b=x0+(x1-x0)*i/n,x0+(x1-x0)*(i+1)/n;q=min(abs(a-c),abs(b-c)) if (a-c)*(b-c)>0 else 0;z=z1-r*.62+math.sqrt(max(0,r*r-q*q))*.62
        if z<z1-.004:caja(a,b,.002,.30,z,z1-.001,W)
def b18():
    h=(.22,2.78,.0,2.62);pared([h]);arco(*h);W=mat('pared',(1,1,1),0,True);L=mat('ladri',(.24,.105,.06),.03);caja(0,3,1.25,1.35,0,2.8,L);caja(.0,.22,.3,1.35,0,2.7,W);caja(2.78,3,.3,1.35,0,2.7,W);caja(0,3,.3,1.35,2.62,2.7,W)
    p=mat('puertab',(.70,.70,.68),.2);caja(.48,1.34,1.18,1.25,.12,2.12,p)
    for z in(.35,1.2):caja(.60,1.22,1.16,1.18,z,z+.62,mat('puertab2',(.60,.60,.58),.2))
    q=(1.72,2.42,1.05,2.05);caja(q[0],q[1],1.2,1.24,q[2],q[3],mat('vidrio',VID,1.));caja(q[0]-.06,q[1]+.06,1.19,1.22,q[3],q[3]+.07,mat('m_bla',BLA,.25));m=mat('hierro',HIE,.3)
    for a in np.arange(q[0],q[1]+.01,.1):cil(a,1.12,q[2],q[3],.009,m)
    for a in np.arange(1.45,2.76,.11):cil(a,.12,.12,1.0,.010,m)
    caja(1.42,2.78,.10,.14,.98,1.02,m);caja(1.42,2.78,.10,.14,.12,.15,m);caja(.0,3.,-.02,1.3,.0,.10,mat('piedra',(.52,.50,.45),.05))
def b19():
    h=(.25,2.75,.0,2.25);pared([h]);p=mat('garajeb',(.66,.66,.64),.2)
    for i in range(9):caja(.25,2.75,.14,.18,i*.25+.008,i*.25+.242,p)
    caja(.25,2.75,.18,.20,0,2.25,mat('oscuro',(.03,.03,.03)));caja(1.42,1.58,.11,.14,1.0,1.04,mat('hierro',HIE,.3));molde(*h,pie=False,w=.10)
def b20():
    h=(.55,2.45,.10,2.35);pared([h]);ventana(*h,per=.3,cort=.25,marco=ALU,nm='alu');t=mat('toldov',(.035,.20,.13),.0)
    for i in range(12):a=i/12;caja(.42,2.58,-.02-a*.62,-.0-a*.62+.02,2.45-a*.55-.05,2.45-a*.55,t)
    caja(.42,2.58,-.66,-.64,1.72,1.92,t)
def b21():
    h=(.55,2.45,.10,2.35);pared([h]);ventana(*h,per=.4,cort=.25,marco=BLA,nm='bla');k=16
    for j in range(k):
        t=mat('toldo%d'%(j%2),[(.62,.58,.48),(.30,.10,.07)][j%2],.0);x=.42+2.16*j/k
        for i in range(12):a=i/12;caja(x,x+2.16/k,-.02-a*.62,-.0-a*.62+.02,2.45-a*.55-.05,2.45-a*.55,t)
        caja(x,x+2.16/k,-.66,-.64,1.72,1.92,t)
def b22():h=(1.05,1.95,1.05,2.2);pared([h]);ventana(*h,per=.97,marco=BLA,nm='bla');molde(*h)
def b23():
    h=(.25,2.75,.0,2.45);pared([h]);p=mat('chapav',(.02,.085,.05),.25);o=mat('oscuro',(.03,.03,.03));caja(.25,2.75,.18,.22,0,2.45,o)
    for a in(.27,1.51):
        caja(a,a+1.22,.12,.17,.02,2.42,p)
        for z in(.12,1.1):caja(a+.1,a+1.12,.105,.12,z,z+.88,p)
        for i in range(4):caja(a+.12+i*.26,a+.30+i*.26,.10,.12,2.08,2.32,mat('vidrio',VID,1.))
    caja(1.40,1.44,.08,.12,1.0,1.25,mat('hierro',HIE,.3))
B=[b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,b10,b11,b12,b13,b14,b15,b16,b17,b18,b19,b20,b21,b22,b23]
def rend(i):
    limpia();MAT.clear();B[i]();sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.device='CPU';sc.render.resolution_x=sc.render.resolution_y=R;sc.view_settings.view_transform='Raw';sc.display_settings.display_device='sRGB';sc.cycles.use_denoising=False;sc.cycles.pixel_filter_type='BLACKMAN_HARRIS';sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGB';sc.render.image_settings.color_depth='16'
    c=bpy.data.cameras.new('c');c.type='ORTHO';c.ortho_scale=3;o=bpy.data.objects.new('c',c);o.location=(1.5,-5,1.5);o.rotation_euler=(math.pi/2,0,0);sc.collection.objects.link(o);sc.camera=o
    w=bpy.data.worlds.new('w');sc.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(0,0,0,1)
    r={}
    for q in('col','masc','nor','ao'):
        for m in MAT.values():
            m.use_nodes=True;t=m.node_tree;t.nodes.clear();e=t.nodes.new('ShaderNodeEmission');s=t.nodes.new('ShaderNodeOutputMaterial');t.links.new(e.outputs[0],s.inputs[0])
            if q=='col':e.inputs[0].default_value=(*m['c'],1)
            elif q=='masc':e.inputs[0].default_value=(1. if m['p'] else 0.,m['g'],0,1)
            elif q=='nor':
                g=t.nodes.new('ShaderNodeNewGeometry');a=t.nodes.new('ShaderNodeVectorMath');a.operation='MULTIPLY_ADD';a.inputs[1].default_value=(.5,.5,.5);a.inputs[2].default_value=(.5,.5,.5);t.links.new(g.outputs['Normal'],a.inputs[0]);t.links.new(a.outputs[0],e.inputs[0])
            else:
                a=t.nodes.new('ShaderNodeAmbientOcclusion');a.inputs['Distance'].default_value=.9;a.samples=16;t.links.new(a.outputs['AO'],e.inputs[0])
        sc.cycles.samples={'ao':24}.get(q,12);sc.render.filepath=f'{OUT}/{i}_{q}.png';bpy.ops.render.render(write_still=True)
for i in ([int(a) for a in sys.argv[sys.argv.index('--')+1:]] if '--' in sys.argv else range(24)):rend(i)
