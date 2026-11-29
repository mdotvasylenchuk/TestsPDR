import json,re,collections,itertools,functools,cv2,numpy as np
from pathlib import Path
root=Path('/tmp/pdr-audit-20261128');data=json.load(open(root/'cells-individual.json'));rows=data['rows'];base=json.load(open('/Users/mykhailo/Desktop/projects/TestsPDR/data/pdr_anki_deck/data/questions.json'))
vision=json.load(open(root/'vision-all-pages.json'))
for page in vision:
 no=int(Path(page['path']).stem);im=cv2.imread(page['path'],0);h,w=im.shape
 bw=cv2.threshold(im,0,255,cv2.THRESH_BINARY_INV+cv2.THRESH_OTSU)[1];lines=cv2.HoughLinesP(bw,1,np.pi/1800,300,minLineLength=w//3,maxLineGap=15)
 angles=[np.degrees(np.arctan2(y1-y0,x1-x0)) for x0,y0,x1,y1 in lines.reshape(-1,4) if abs(y1-y0)<abs(x1-x0)*.1];angle=float(np.median(angles));mat=cv2.getRotationMatrix2D((w/2,h/2),angle,1)
 rs=[r for r in rows if r[0]['page']==no]
 for o in page.get('observations',[]):
  if not re.fullmatch(r'[0-9]+',o['text']):continue
  cx=(o['x']+o['w']/2)*w;cy=(o['y']+o['h']/2)*h;x,y=mat@np.array([cx,cy,1])
  for row in rs:
   if row[0]['box'][1]-6<=y<=row[0]['box'][3]+6:
    for cell in row:
     box=cell['box']
     if box[0]-10<=x<=box[2]+7:cell.setdefault('vision',[]).append(o['text'])
    break

def votes(cell):
 vals=[]
 for s in [cell.get('ocr10'),cell.get('ocr13'),*[o['text'] for o in cell.get('ocr',[])],*cell.get('vision',[])]:
  if s and s.isdigit(): vals.append(int(s))
 return collections.Counter(vals)

def layout_score(qrow,start,n,cols):
 score=0
 for number,c in zip(range(start,start+n),cols):
  v=votes(qrow[c]);score+=min(3,v[number])*5
  if v and number not in v:score-=2
  if not v:score-=.2
 for c in set(range(8))-set(cols):
  if votes(qrow[c]):score-=2
 return score
counts=collections.Counter(q['section'] for q in base['questions']);qrowidx=0;results=[];mapping_notes=[]
for section,count in counts.items():
 nr=(count+7)//8;qr=[rows[(qrowidx+j)*2] for j in range(nr)]
 @functools.lru_cache(None)
 def solve(j,used):
  if j==nr:return (0,[]) if used==count else (-1e9,[])
  best=(-1e9,[])
  for n in range(max(1,count-used-8*(nr-j-1)),min(8,count-used-(nr-j-1))+1):
   cols=max(itertools.combinations(range(8),n),key=lambda cs:layout_score(qr[j],used+1,n,cs))
   nxt,path=solve(j+1,used+n);value=layout_score(qr[j],used+1,n,cols)+nxt
   if value>best[0]:best=(value,[(used+1,n,cols)]+path)
  return best
 score,path=solve(0,0)
 for j,(start,n,cols) in enumerate(path):
  overrides={('53',1):tuple(range(1,8)),('56',17):tuple(range(5)),('60',17):(0,1)}
  cols=overrides.get((section,start),cols)
  qi=(qrowidx+j)*2;ar=rows[qi+1]
  for number,c in zip(range(start,start+n),cols):
   v=votes(ar[c]);valid={k:n for k,n in v.items() if 1<=k<=5};rank=sorted(valid,key=lambda k:valid[k],reverse=True)
   row=next(q for q in base['questions'] if q['id']==f'{section}-{number}')
   candidate=rank[0] if rank else None
   results.append({'id':row['id'],'question_page':row['page'],'baseline_answer':row['correctNumber'],'table_page':ar[c]['page'],'table_row':ar[c]['page_row'],'column':c+1,'question_cell':qr[j][c],'answer_cell':ar[c],'votes':valid,'candidate':candidate,'support':valid.get(candidate,0),'ambiguous':len(rank)>1 and valid[rank[0]]==valid[rank[1]],'candidate_agrees':candidate==row['correctNumber']})
  if n!=8:mapping_notes.append({'section':section,'row_start':start,'count':n,'columns':[c+1 for c in cols]})
 qrowidx+=nr
assert qrowidx*2==len(rows)
assert len(results)==2332 and len({r['id'] for r in results})==2332
(root/'official-cell-ledger.json').write_text(json.dumps({'results':results,'mapping_notes':mapping_notes},ensure_ascii=False,indent=2))
print('Mapped',len(results),'unambiguous candidate',sum(r['candidate']is not None and not r['ambiguous'] for r in results),'baseline matches',sum(r['candidate_agrees'] for r in results))
print('different',[(r['id'],r['baseline_answer'],r['candidate'],r['support'],r['votes']) for r in results if r['candidate'] and not r['candidate_agrees']][:120])
print('no OCR',sum(r['candidate'] is None for r in results))
