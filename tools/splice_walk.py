# Folhas de andar armadas com passada real (v2): pernas da folha sem arma + tronco/braços/arma da armada.
# Armas abaixo da cintura preservadas por formas definidas à mão (cápsulas e caixas, em coordenadas do quadro 1).
import sys, os, numpy as np
from PIL import Image
SRC=sys.argv[1]; OUT=sys.argv[2]
CUT={"down":111,"side":113,"up":111}
ARM_ROWS=19      # nas vistas frente/costas, as mãos pendem até ~cut+19
LEG_HALF=24      # meia-largura da faixa central das pernas
SHAPES={  # (tipo, params)
 ("sword","up"):[("cap",(163,104,194,186,7))],
 ("sword","down"):[("cap",(116,103,86,125,6))],
 ("spear","down"):[("cap",(120,98,64,152,6))],
 ("spear","side"):[("cap",(132,96,72,160,6))],
 ("spear","up"):[("cap",(177,98,156,178,6))],
 ("axe","down"):[("cap",(114,98,74,140,6))],
 ("axe","up"):[("box",(156,104,196,158)),("cap",(166,104,180,128,5))],
}
def frames(path):
    im=np.array(Image.open(path).convert("RGBA")); fw=im.shape[1]//4
    return [im[:,i*fw:(i+1)*fw].copy() for i in range(4)]
def feet(a): ys=np.where(a[:,:,3].max(1)>40)[0]; return int(ys.max())
def band_cx(a,y0,y1):
    xs=np.where(a[y0:y1,:,3]>40)[1]; return float(np.median(xs)) if len(xs) else a.shape[1]/2
def shape_mask(h,w,shapes):
    yy,xx=np.mgrid[0:h,0:w]; m=np.zeros((h,w),bool)
    for kind,p in shapes:
        if kind=="cap":
            x0,y0,x1,y1,r=p; v=np.array([x1-x0,y1-y0],float); L=(v**2).sum()
            t=np.clip(((xx-x0)*v[0]+(yy-y0)*v[1])/L,0,1); px=x0+t*v[0]; py=y0+t*v[1]
            m|=(xx-px)**2+(yy-py)**2<=r*r
        else:
            x0,y0,x1,y1=p; m|=(xx>=x0)&(xx<=x1)&(yy>=y0)&(yy<=y1)
    return m
def build(weapon,d,src_frame=1):
    A0=frames(f"{SRC}/{weapon}/walk_{d}.png")[src_frame]
    U=frames(f"{SRC}/walk_{d}.png")
    h,w,_=A0.shape; cut=CUT[d]
    wm=shape_mask(h,w,SHAPES.get((weapon,d),[]))&(A0[:,:,3]>0); wm[:cut]=False
    acx=band_cx(A0,cut-14,cut); af=feet(A0)
    uf=max(feet(u) for u in U); dy=af-uf
    out=[]
    for Ui in U:
        uh,uw,_=Ui.shape
        ucx=band_cx(Ui,cut-14,cut); dx=int(round(acx-ucx))
        F=np.zeros_like(A0)
        for y in range(cut-6,uh):
            ty=y+dy
            if 0<=ty<h:
                xs=np.arange(uw); tx=xs+dx; ok=(tx>=0)&(tx<w)
                row=Ui[y,xs[ok]]; cur=F[ty,tx[ok]]
                F[ty,tx[ok]]=np.where(row[:,3:4]>0,row,cur)
        # mãos/braços: vêm da armada; apaga os braços balançando da folha sem arma (faixa da cintura)
        xs=np.arange(w); half=LEG_HALF if d in ("down","up") else 21
        outer=np.abs(xs-acx)>half
        for y in range(cut-6,min(h,cut+ARM_ROWS)):
            F[y,outer]=0
            if y>=cut:
                sel=outer&(A0[y,:,3]>0)&(d in ("down","up")); F[y,sel]=A0[y,sel]
        top=A0[:cut]; sel=top[:,:,3]>0; F[:cut][sel]=top[sel]
        F[wm]=A0[wm]
        out.append(F)
    sheet=np.concatenate(out,axis=1)
    os.makedirs(f"{OUT}/{weapon}",exist_ok=True)
    Image.fromarray(sheet).save(f"{OUT}/{weapon}/walk_{d}.png")
    return int(wm.sum())
JOBS=[("sword","down"),("sword","side"),("sword","up"),("spear","down"),("spear","side"),("spear","up"),("axe","down"),("axe","up"),("raged","up")]
if __name__=="__main__":
    for w_,d in JOBS: print(w_,d,"weapon px:",build(w_,d))
