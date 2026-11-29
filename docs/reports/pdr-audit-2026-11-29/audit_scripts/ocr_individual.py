import json,subprocess,concurrent.futures,os
from PIL import Image
from pathlib import Path
root=Path('/private/tmp/pdr-audit-20261128');data=json.load(open(root/'cells-ocr.json'));out=root/'digits';out.mkdir(exist_ok=True)
jobs=[]
for n,row in enumerate(data['rows']):
 sheet=Image.open(root/'cell-sheets'/f'{n//32:02}.png')
 for c,cell in enumerate(row):
  p=out/f'{n:03}-{c+1}.png';sheet.crop((c*280,n%32*130,(c+1)*280,(n%32+1)*130)).save(p)
  jobs.append((n,c,p))
def run(job):
 n,c,p=job
 for mode in [10,13]:
  r=subprocess.run(['tesseract',str(p),'stdout','--psm',str(mode),'-c','tessedit_char_whitelist=0123456789'],capture_output=True,text=True,env={**os.environ,'OMP_THREAD_LIMIT':'1'})
  data['rows'][n][c][f'ocr{mode}']=r.stdout.strip()
 return n
with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
 for i,n in enumerate(pool.map(run,jobs)):
  if i%400==0:print('cells',i,'/',len(jobs),flush=True)
json.dump(data,open(root/'cells-individual.json','w'),indent=2)
print('Done all',len(jobs),'cells in two OCR modes',flush=True)
