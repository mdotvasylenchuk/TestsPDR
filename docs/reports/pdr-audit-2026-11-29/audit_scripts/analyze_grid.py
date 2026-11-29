import cv2,numpy as np
from pathlib import Path
for p in sorted(Path('/tmp/pdr-audit-20261128/answer-full').glob('*.png')):
 im=cv2.imread(str(p),0); bw=cv2.threshold(im,0,255,cv2.THRESH_BINARY_INV+cv2.THRESH_OTSU)[1]
 lines=cv2.HoughLinesP(bw,1,np.pi/1800,300,minLineLength=im.shape[1]//3,maxLineGap=15)
 angles=[np.degrees(np.arctan2(y1-y0,x1-x0)) for x0,y0,x1,y1 in (lines.reshape(-1,4) if lines is not None else []) if abs(y1-y0)<abs(x1-x0)*.1]
 angle=float(np.median(angles)) if angles else 0
 im=cv2.warpAffine(im,cv2.getRotationMatrix2D((im.shape[1]/2,im.shape[0]/2),angle,1),(im.shape[1],im.shape[0]),borderValue=255)
 cv2.imwrite(str(p.with_name('deskew-'+p.name)),im)
 bw=cv2.adaptiveThreshold(im,255,cv2.ADAPTIVE_THRESH_MEAN_C,cv2.THRESH_BINARY_INV,31,12)
 def centers(mask,axis,threshold):
  idx=np.where((mask>0).sum(axis=axis)>threshold)[0];groups=[]
  for n in idx:
   if groups and n-groups[-1][-1]<5:groups[-1].append(int(n))
   else:groups.append([int(n)])
  return [round(np.mean(g)) for g in groups]
 horiz=cv2.morphologyEx(bw,cv2.MORPH_OPEN,np.ones((1,im.shape[1]//6),np.uint8))
 vert=cv2.morphologyEx(bw,cv2.MORPH_OPEN,np.ones((im.shape[0]//8,1),np.uint8))
 ys=centers(horiz,1,im.shape[1]*.15); xs=centers(vert,0,im.shape[0]*.05)
 print(p.name,im.shape,'angle',round(angle,2),'ys',len(ys),ys[:5],ys[-4:],'xs',xs)
