import json,collections,numpy as np
from PIL import Image,ImageOps,ImageChops,ImageDraw
from pathlib import Path
r=Path('/tmp/pdr-audit-20261128');x=json.load(open(r/'sirkostya-comparison.json'));rows=[]
svgmap=json.load(open(r/'sirk-svg-raster-map.json'))
def canonical(path):
 path=svgmap.get(path,path)
 im=Image.open(path).convert('RGB'); gray=np.array(ImageOps.grayscale(im));ys,xs=np.where(gray<245)
 if len(xs):im=im.crop((max(0,int(xs.min())-1),max(0,int(ys.min())-1),min(im.width,int(xs.max())+2),min(im.height,int(ys.max())+2)))
 return im
for q in x['questions']:
 if q['status']!='mapped' or not q['baseline_images'] or not q['upstream_images']:continue
 b=q['baseline_images'];u=q['upstream_images'];pair={'id':q['baseline_id'],'baseline_count':len(b),'upstream_count':len(u)}
 if len(b)==len(u)==1 and (u[0].get('pixels_available') or svgmap.get(u[0]['path'])):
  bi=canonical(b[0]['path']);ui=canonical(u[0]['path'])
  def dh(im):
   v=np.array(im.convert('L').resize((9,8)));return v[:,1:]>v[:,:-1]
  pair.update(baseline_path=b[0]['path'],upstream_path=svgmap.get(u[0]['path'],u[0]['path']),upstream_original_path=u[0]['path'],dhash_distance=int(np.count_nonzero(dh(bi)!=dh(ui))),rgb_mae=float(np.abs(np.array(bi.resize((96,96))).astype(float)-np.array(ui.resize((96,96))).astype(float)).mean()),same_pixels=bi.size==ui.size and ImageChops.difference(bi,ui).getbbox() is None)
 else:pair['reason']='composite_or_missing_file'
 rows.append(pair)
json.dump(rows,open(r/'sirkostya-image-comparison.json','w'),ensure_ascii=False,indent=2)
rank=sorted([p for p in rows if 'dhash_distance'in p],key=lambda p:(p['dhash_distance'],p['rgb_mae']),reverse=True)
print('Pairs',len(rows),'comparable',len(rank),'dhash>=15',sum(p['dhash_distance']>=15 for p in rank));print([(p['id'],p['dhash_distance'],round(p['rgb_mae'],1)) for p in rank[:25]])
for index,start in enumerate(range(0,min(len(rank),60),12)):
 canvas=Image.new('RGB',(1000,6*240),'white');draw=ImageDraw.Draw(canvas)
 for j,p in enumerate(rank[start:start+12]):
  col=j%2;row=j//2;y=row*240;x0=col*500
  draw.text((x0+5,y+5),f"{p['id']} dh={p['dhash_distance']} mae={p['rgb_mae']:.1f}",fill='black')
  for k,key in enumerate(['baseline_path','upstream_path']):
   im=Image.open(p[key]).convert('RGB');im.thumbnail((245,205));canvas.paste(im,(x0+k*250,y+28))
 canvas.save(r/f'sirk-image-outliers-{index}.jpg')
