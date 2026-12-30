"""Junta la foto aérea a 1 m y a 0,5 m por punto."""
import numpy as np,os
from PIL import Image
from base import LIM
X0,Y1,W,H=-10240,4096,13824,8192            # oeste, norte
A=np.zeros((H,W,3),np.uint8);n=0
for i in range(-20,7):
    for j in range(-8,8):
        f=f'orto/{i}_{j}.jpg'
        if not os.path.exists(f):continue
        t=np.asarray(Image.open(f).convert('RGB').resize((512,512),Image.BOX));x=i*512-X0;y=Y1-(j+1)*512
        if x<0 or y<0 or x+512>W or y+512>H:
            print('fuera',i,j);continue
        A[y:y+512,x:x+512]=t;n+=1
np.save('foto1m.npy',A);print(n,A.mean((0,1)));Image.fromarray(A[::8,::8]).save('/tmp/mos.jpg')
