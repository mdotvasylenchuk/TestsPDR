import json,hashlib,collections,pathlib,re,datetime
from PIL import Image,ImageChops,ImageStat
ROOT=pathlib.Path('/Users/mykhailo/Desktop/projects/TestsPDR/data/pdr_anki_deck')
BR=pathlib.Path('/tmp/pdr-audit-20261128/brut')
OUT=BR.parent
basepath=ROOT/'data/questions.json';brpath=BR/'data/questions.json'
a=json.loads(basepath.read_text());b=json.loads(brpath.read_text());aa=a['questions'];bb=b['questions']
norm=lambda s:' '.join(s.split())
def key(q):return f"{'33' if q['section'].startswith('33.') else q['section']}-{q['number']}"
by=collections.defaultdict(list)
for q in bb:by[key(q)].append(q)
ac=collections.Counter(q['id'] for q in aa)
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def dh(im):
 im=im.convert('L').resize((9,8));v=list(im.getdata());return sum((v[y*9+x]>v[y*9+x+1])<<(y*8+x) for y in range(8) for x in range(8))
counts=collections.Counter();records=[];imagepairs=[]
for q in aa:
 bs=by.get(q['id'],[])
 if len(bs)!=1:records.append({'id':q['id'],'mapping_matches':len(bs)});continue
 r=bs[0];diff={};counts['matched_questions']+=1
 for name in ['text','options','correctIndex','correctNumber']:
  if q[name]!=r[name]:diff[name]={'baseline':q[name],'brut':r[name]};counts[name+'_exact_mismatch']+=1
 if norm(q['text'])!=norm(r['text']):counts['text_normalized_mismatch']+=1;diff['text_normalized_mismatch']=True
 if list(map(norm,q['options']))!=list(map(norm,r['options'])):counts['options_normalized_mismatch']+=1;diff['options_normalized_mismatch']=True
 qt=q['options'][q['correctIndex']];rt=r['options'][r['correctIndex']]
 if qt!=rt:counts['correct_text_exact_mismatch']+=1;diff['correct_text']={'baseline':qt,'brut':rt}
 if norm(qt)!=norm(rt):counts['correct_text_normalized_mismatch']+=1
 if q.get('legacyId')!=r['id']:counts['legacy_id_mismatch']+=1;diff['legacyId']={'baseline':q.get('legacyId'),'brut':r['id']}
 qi=q.get('images',[]);ri=r.get('images',[])
 if len(qi)!=len(ri):counts['image_count_mismatch']+=1;diff['image_count']={'baseline':len(qi),'brut':len(ri),'baseline_paths':qi,'brut_paths':ri}
 pairs=[]
 for i,(qp,rp) in enumerate(zip(qi,ri)):
  p=ROOT/'data'/qp;s=BR/rp
  pair={'id':q['id'],'ordinal':i+1,'baseline_path':str(p),'brut_path':str(s),'baseline_exists':p.exists(),'brut_exists':s.exists()}
  if p.exists() and s.exists():
   pair.update(baseline_sha256=digest(p),brut_sha256=digest(s));pair['bytes_equal']=pair['baseline_sha256']==pair['brut_sha256']
   with Image.open(p) as x,Image.open(s) as y:
    x=x.convert('RGB');y=y.convert('RGB');pair.update(baseline_size=x.size,brut_size=y.size);pair['pixels_equal']=x.size==y.size and x.tobytes()==y.tobytes();pair['dhash_hamming']=bin(dh(x)^dh(y)).count('1')
    z=y.resize(x.size);pair['resized_mean_absolute_channel_error']=sum(ImageStat.Stat(ImageChops.difference(x,z)).mean)/3
   counts['image_pairs']+=1;counts['image_bytes_equal']+=pair['bytes_equal'];counts['image_pixels_equal']+=pair['pixels_equal'];counts['image_dhash_equal']+=pair['dhash_hamming']==0
  else:counts['missing_image_file']+=1
  pairs.append(pair);imagepairs.append(pair)
 if pairs and any(not v.get('pixels_equal') for v in pairs):diff['image_comparison']=pairs
 records.append({'id':q['id'],'brut_id':r['id'],'page':q.get('page'),'verified':q.get('verified'),'has_content_difference':bool(diff),'differences':diff})
summary={'baseline_questions':len(aa),'brut_questions':len(bb),'baseline_sections':len(a['sections']),'brut_sections':len(b['sections']),'baseline_duplicate_ids':[k for k,v in ac.items() if v>1],'brut_mapped_duplicate_ids':{k:[q['id'] for q in v] for k,v in by.items() if len(v)>1},'baseline_missing_in_brut':sorted(set(ac)-set(by)),'brut_missing_in_baseline':sorted(set(by)-set(ac)),'counts':dict(counts),'baseline_verified_counts':dict(collections.Counter(q.get('verified') for q in aa)),'brut_section33_subsections':dict(collections.Counter(q['section'] for q in bb if q['section'].startswith('33.'))),'questions_with_any_difference':sum(q.get('has_content_difference',False) for q in records)}
report={'generated_utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'baseline':{'file':str(basepath),'sha256':digest(basepath)},'brut':{'url':'https://github.com/Brut322/pdr-test','commit':'ee8f17b052d50475cd00156b21ca7b2f3cfe8cc1','commit_date':'2026-08-30T01:44:01+03:00','file':str(brpath),'sha256':digest(brpath)},'method':{'mapping':'Brut section 33.* -> official 33, preserving question number; all other sections unchanged','normalization':'Python str.split then single space join; no punctuation/case/Unicode substitutions','images':'Ordered image pairs; SHA256 bytes; RGB pixel equality; 64-bit dHash; mean absolute RGB channel error after resizing Brut to baseline size. dHash equality is approximate and cannot establish content correctness.'},'summary':summary,'questions':records,'image_pairs':imagepairs}
(OUT/'brut-comparison.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
print(json.dumps(summary,ensure_ascii=False,indent=2))
for q in records:
 d={k:v for k,v in q.get('differences',{}).items() if k!='image_comparison'}
 if d:print(q['id'],json.dumps(d,ensure_ascii=False))
