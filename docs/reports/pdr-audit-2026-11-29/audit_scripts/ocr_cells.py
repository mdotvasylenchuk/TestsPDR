import cv2,numpy as np,json,subprocess,csv,concurrent.futures,os
from pathlib import Path
from PIL import Image,ImageOps
root=Path('/tmp/pdr-audit-20261128');out=root/'cell-sheets';out.mkdir(exist_ok=True)
grid=json.load(open(root/'grid.json'));allrows=[]
for page in grid:
 im=cv2.imread(page['path'],0)
 for row in page['rows']:
  cells=[]
  for col,box in enumerate(row['cells']):
   x0,y0,x1,y1=box
   # Track the slowly drifting vertical rules before cropping each cell.
   yy0=max(0,y0-2);yy1=min(im.shape[0],y1+2)
   dark=255-im[yy0:yy1].astype(float)
   proj=np.percentile(dark,15,axis=0)
   base=page['rows'][0]['cells'][0][0]-5
   offsets=range(-20,26)
   off=max(offsets,key=lambda off:sum(max(proj[max(0,round(base+140.6*k+off)-2):round(base+140.6*k+off)+3]) for k in range(9)))
   left=round(base+off+140.6*col);right=round(base+off+140.6*(col+1))
   crop=im[y0:y1,left+10:right-7]
   crop=np.asarray(ImageOps.autocontrast(Image.fromarray(crop),cutoff=.2))
   ink=int(np.count_nonzero(crop<160))
   cells.append({'page':page['page'],'page_row':row['index'],'column':col+1,'box':[left+10,y0,right-7,y1],'ink':ink})
   canvas=np.full((130,280),255,dtype='uint8')
   if ink>12:
    h,w=crop.shape;scale=min(2,100/h,250/w);g=cv2.resize(crop,(round(w*scale),round(h*scale)),interpolation=cv2.INTER_CUBIC)
    h,w=g.shape;canvas[(130-h)//2:(130-h)//2+h,(280-w)//2:(280-w)//2+w]=g
   cells[-1]['tile']=canvas
  allrows.append(cells)
jobs=[]
for start in range(0,len(allrows),32):
 rs=allrows[start:start+32];sheet=np.full((len(rs)*130,8*280),255,dtype='uint8')
 for r,cells in enumerate(rs):
  for c,cell in enumerate(cells):sheet[r*130:(r+1)*130,c*280:(c+1)*280]=cell['tile']
 path=out/f'{start//32:02}.png';cv2.imwrite(str(path),sheet);jobs.append((start,path))
for rs in allrows:
 for cell in rs:cell.pop('tile')
def run(job):
 start,p=job;prefix=p.with_suffix('')
 subprocess.run(['tesseract',str(p.resolve()),str(prefix.resolve()),'--psm','6','-c','tessedit_char_whitelist=0123456789','tsv'],check=True,env={**os.environ,'OMP_THREAD_LIMIT':'1'},stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
 for o in csv.DictReader(open(str(prefix)+'.tsv'),delimiter='\t'):
  if not o['text'].strip():continue
  row=round((int(o['top'])+int(o['height'])/2-65)/130);col=round((int(o['left'])+int(o['width'])/2-140)/280)
  if 0<=row<min(32,len(allrows)-start) and 0<=col<8:
   cell=allrows[start+row][col];cell.setdefault('ocr',[]).append({'text':o['text'],'confidence':float(o['conf'])})
 print('sheet',start//32,'done',flush=True)
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:list(pool.map(run,jobs))
json.dump({'rows':allrows},open(root/'cells-ocr.json','w'),indent=2)
print('rows',len(allrows),'cells',len(allrows)*8,'done',flush=True)
