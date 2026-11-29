import cv2,numpy as np,json
from pathlib import Path
root=Path('/tmp/pdr-audit-20261128/answer-full');result=[]
for p in sorted(root.glob('deskew-*.png')):
 n=int(p.stem.split('-')[1]);im=cv2.imread(str(p),0)
 bw=cv2.adaptiveThreshold(im,255,cv2.ADAPTIVE_THRESH_MEAN_C,cv2.THRESH_BINARY_INV,31,12)
 horiz=cv2.morphologyEx(bw,cv2.MORPH_OPEN,np.ones((1,400),np.uint8));idx=np.where((horiz>0).sum(axis=1)>375)[0];gs=[]
 for v in idx:
  if gs and v-gs[-1][-1]<5:gs[-1].append(v)
  else:gs.append([v])
 ys=[round(float(np.mean(g))) for g in gs]
 # Expand missing faint horizontal rules using local normal row pitch.
 fixed=[ys[0]]
 for y in ys[1:]:
  count=max(1,round((y-fixed[-1])/54)) if y-fixed[-1]>95 else 1
  start=fixed[-1]
  fixed.extend([round(start+(y-start)*i/count) for i in range(1,count+1)])
 start={1:509,2:514,3:504,4:510,5:512,6:510,7:512,8:500,9:511,10:510,11:505}[n]
 rows=[]
 for r,(y0,y1) in enumerate(zip(fixed,fixed[1:])):
  rows.append({'index':r,'y0':y0,'y1':y1,'cells':[[round(start+140.6*c+5),y0+6,round(start+140.6*(c+1)-5),y1-6] for c in range(8)]})
 result.append({'page':n,'path':str(p),'detected_lines':ys,'lines':fixed,'rows':rows})
 print(n,'rows',len(rows),'large gaps',[(a,b) for a,b in zip(ys,ys[1:]) if b-a>75])
json.dump(result,open(root.parent/'grid.json','w'),indent=2)
