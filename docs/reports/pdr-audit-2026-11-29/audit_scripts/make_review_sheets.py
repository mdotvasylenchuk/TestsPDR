import json,collections
from PIL import Image,ImageOps,ImageDraw
from pathlib import Path
p=Path('/tmp/pdr-audit-20261128');rows=json.load(open(p/'official-cell-ledger.json'))['results'];reviewed=set(json.load(open(p/'review-weak-ids.json')));pending=[r for r in rows if r['id'] in reviewed]
for sheet,start in enumerate(range(0,len(pending),80)):
 canvas=Image.new('RGB',(1280,10*120),'white');draw=ImageDraw.Draw(canvas)
 for j,r in enumerate(pending[start:start+80]):
  col=j%8;row=j//8;b=r['answer_cell']['box'];im=Image.open(p/'answer-full'/f"deskew-{r['table_page']:02}.png").convert('L');crop=im.crop((b[0]-3,b[1]-3,b[2]+3,b[3]+3));crop=ImageOps.autocontrast(crop);crop.thumbnail((145,85));canvas.paste(crop,(col*160+5,row*120+25));draw.text((col*160+5,row*120+4),r['id'],fill='black')
 canvas.save(p/f'review-weak-{sheet}.png')
 print(sheet,[r['id'] for r in pending[start:start+80]])
json.dump([r['id'] for r in pending],open(p/'review-weak-ids.json','w'))
print('Pending first10',len(pending))
