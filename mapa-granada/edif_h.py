"""Edificios reales: plantas, tipo de fachada, paredes que se ven y tejados."""
from base import *
import math,re,random,hashlib
from collections import defaultdict,Counter
def num(s,d=0.):
    m=re.match(r'[\d.]+',str(s or ''));return float(m[0]) if m else d
Z=np.load('relieve.npy');X0,Y0,E=-10200,-4500,4.
def alto(x,y):
    x=np.clip((np.asarray(x)-X0)/E,0,Z.shape[1]-1.001);y=np.clip((np.asarray(y)-Y0)/E,0,Z.shape[0]-1.001);i=x.astype(int);j=y.astype(int);u=x-i;v=y-j
    return (Z[j,i]*(1-u)+Z[j,i+1]*u)*(1-v)+(Z[j+1,i]*(1-u)+Z[j+1,i+1]*u)*v
CASCO=Polygon([(-450,-150),(-380,500),(-250,1300),(900,1400),(2300,1150),(2300,600),(1900,150),(1400,-450),(900,-900),(250,-900),(-200,-450)])
ALHAMBRA=Polygon([(430,60),(420,330),(800,420),(1500,330),(1700,0),(1300,-250),(700,-150)])
