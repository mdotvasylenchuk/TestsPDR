import json,pathlib,collections,unicodedata,re,hashlib,subprocess,difflib
ROOT=pathlib.Path('/Users/mykhailo/Desktop/projects/TestsPDR'); OUT=pathlib.Path('/tmp/pdr-audit-20261128'); UP=OUT/'sirkostya'
base=json.load(open(ROOT/'data/pdr_anki_deck/data/questions.json')); B=base['questions']; chapters={p.stem:json.load(open(p)) for p in sorted((UP/'src/lib/tests').glob('*.json'))}
def norm(s):
 s=unicodedata.normalize('NFKC',s).translate(str.maketrans({'’':"'",'ʼ':"'",'‘':"'",'`':"'",'–':'-','—':'-','−':'-','\u00ad':''}));return re.sub(r'\s+',' ',s).strip().casefold()
def bk(q):return norm(q['text']),tuple(map(norm,q['options']))
def uk(q):return norm(q['name']),tuple(norm(a['text']) for a in q['answers'])
sections={s['id']:[q for q in B if q['section']==s['id']] for s in base['sections']}
mapping={}; scores={}
for sid,qs in sections.items():
 keys=set(bk(q) for q in qs); ranking=sorted(((sum(uk(u) in keys for u in us),ch) for ch,us in chapters.items()),reverse=True)
 if ranking[0][0]:mapping[sid]=ranking[0][1];scores[sid]=ranking[:3]
print('mapped',len(mapping),'unique',len(set(mapping.values())))
rows=[]
for sid,ch in mapping.items():
 bs=sections[sid];us=chapters[ch];pair=sum(bk(b)==uk(u) for b,u in zip(bs,us));same_text=sum(norm(b['text'])==norm(u['name']) for b,u in zip(bs,us));
 print(sid,len(bs),len(us),'pair',pair,'text',same_text,ch)
 for i,(b,u) in enumerate(zip(bs,us),1):
  if bk(b)!=uk(u): rows.append({'id':b['id'],'chapter':ch,'number':i,'btext':b['text'],'utext':u['name'],'boptions':b['options'],'uoptions':[a['text'] for a in u['answers']],'bcorrect':b['correctNumber'],'ucorrect':[j+1 for j,a in enumerate(u['answers']) if a['isCorrect']]})
json.dump(rows,open(OUT/'sirkostya-prelim.json','w'),ensure_ascii=False,indent=2)
print('differences',len(rows)); print('textdiff',sum(norm(r['btext'])!=norm(r['utext']) for r in rows));print('ansdiff',[(r['id'],r['bcorrect'],r['ucorrect']) for r in rows if [r['bcorrect']]!=r['ucorrect']])
mapping.pop('51',None)
M={};used=set();evidence={}
for sid,ch in mapping.items():
 bs=sections[sid];us=chapters[ch]
 for keyfnB,keyfnU,kind in [(bk,uk,'normalized_question_and_ordered_options'),(lambda b:norm(b['text']),lambda u:norm(u['name']),'normalized_unique_question_text'),(lambda b:tuple(map(norm,b['options'])),lambda u:tuple(norm(a['text']) for a in u['answers']),'normalized_unique_ordered_options')]:
  bd=collections.defaultdict(list);ud=collections.defaultdict(list)
  for b in bs:
   if b['id'] not in M:bd[keyfnB(b)].append(b)
  for j,u in enumerate(us):
   if (ch,j) not in used:ud[keyfnU(u)].append(j)
  for key,bl in bd.items():
   ul=ud.get(key,[])
   if len(bl)==1 and len(ul)==1:
    b=bl[0];j=ul[0]
    if kind=='normalized_unique_ordered_options' and difflib.SequenceMatcher(None,norm(b['text']),norm(us[j]['name'])).ratio()<.7:continue
    M[b['id']]=(ch,j);used.add((ch,j));evidence[b['id']]=kind
 # Handle exact duplicate signatures in corresponding positions, never fuzzy-only
 for b in bs:
  j=b['number']-1
  if b['id'] not in M and (ch,j) not in used and j<len(us) and bk(b)==uk(us[j]):M[b['id']]=(ch,j);used.add((ch,j));evidence[b['id']]='normalized_pair_duplicate_resolved_by_chapter_position'
print('confirmed matched',len(M),'remaining',len(B)-len(M))
for b in B:
 if b['id'] in M or b['section']=='51':continue
 ch=mapping[b['section']];cs=[]
 for j,u in enumerate(chapters[ch]):
  if (ch,j) not in used:
   ratio=difflib.SequenceMatcher(None,norm(b['text']),norm(u['name'])).ratio();cs.append((round(ratio,3),j+1,u['name'],[a['text'] for a in u['answers']]))
 print('REMAIN',b['id'],b['text'],b['options'],sorted(cs,reverse=True)[:2])
manual=['12-16','13-4','15-10','16.2-1','17-8','33-38','33-39','33-155','33-350','53-6']
for bid in manual:
 b=next(b for b in B if b['id']==bid);ch=mapping[b['section']];j=b['number']-1;u=chapters[ch][j]
 print('MANUAL',bid,'B',b['options'],'U',[a['text'] for a in u['answers']])
 assert (ch,j) not in used
 M[bid]=(ch,j);used.add((ch,j));evidence[bid]='manual_text_and_partial_option_anchors_with_confirmed_chapter_position'
print('ANS DISAGREE')
for b in B:
 if b['id'] not in M:continue
 ch,j=M[b['id']];u=chapters[ch][j];uc=[i+1 for i,a in enumerate(u['answers']) if a['isCorrect']]
 if [b['correctNumber']]!=uc:print(b['id'],'=>',ch,j+1,b['correctNumber'],uc,b['text'],b['options'],[a['text'] for a in u['answers']])
from PIL import Image
imgcache={}
def imeta(p):
 p=pathlib.Path(p)
 if str(p) in imgcache:return imgcache[str(p)]
 if not p.exists():r={'path':str(p),'available':False};imgcache[str(p)]=r;return r
 data=p.read_bytes();r={'path':str(p),'available':True,'file_bytes':len(data),'sha256':hashlib.sha256(data).hexdigest()}
 if data.startswith(b'version https://git-lfs.github.com/spec/v1'):
  m=re.search(rb'oid sha256:([a-f0-9]+)',data);r.update(lfs_pointer=True,lfs_object_sha256=m[1].decode() if m else None,pixels_available=False)
 else:
  try:
   with Image.open(p) as im:r.update(width=im.width,height=im.height,mode=im.mode,pixel_sha256=hashlib.sha256(im.convert('RGBA').tobytes()).hexdigest(),pixels_available=True)
  except Exception as e:r.update(pixels_available=False,format=p.suffix,error=type(e).__name__)
 imgcache[str(p)]=r;return r
rows=[];counts=collections.Counter();disagreements=[];reorders=[]
for b in B:
 r={'baseline_id':b['id'],'baseline_section':b['section'],'baseline_number':b['number'],'baseline_pdf_page':b.get('page'),'baseline_text':b['text'],'baseline_options':b['options'],'baseline_correct_number':b['correctNumber'],'baseline_correct_text':b['options'][b['correctNumber']-1],'baseline_images':[imeta(ROOT/'data/pdr_anki_deck/data'/p) for p in b['images']]}
 if b['id'] not in M:r.update(status='missing_upstream',reason='entire_section_51_absent');counts['missing_upstream']+=1;rows.append(r);continue
 ch,j=M[b['id']];u=chapters[ch][j];opts=[a['text'] for a in u['answers']];nums=[i+1 for i,a in enumerate(u['answers']) if a['isCorrect']];txts=[a['text'] for a in u['answers'] if a['isCorrect']]
 r.update(status='mapped',mapping_evidence=evidence[b['id']],upstream_file=f'src/lib/tests/{ch}.json',upstream_number=j+1,upstream_text=u['name'],upstream_options=opts,upstream_correct_numbers=nums,upstream_correct_texts=txts,upstream_images=[imeta(UP/'src/lib/images'/u['image'])] if u.get('image') else [],text_exact=b['text']==u['name'],text_normalized_equal=norm(b['text'])==norm(u['name']),ordered_options_exact=b['options']==opts,ordered_options_normalized_equal=list(map(norm,b['options']))==list(map(norm,opts)),correct_number_equal=[b['correctNumber']]==nums,correct_text_exact=[r['baseline_correct_text']]==txts,correct_text_normalized_equal=[norm(r['baseline_correct_text'])]==list(map(norm,txts)),question_position_equal=b['number']==j+1)
 r['image_count_equal']=len(r['baseline_images'])==len(r['upstream_images'])
 r['image_byte_hash_intersection']=sorted(set(x['sha256'] for x in r['baseline_images'] if x.get('available')) & set(x.get('lfs_object_sha256',x.get('sha256')) for x in r['upstream_images'] if x.get('available')))
 r['image_pixel_comparison']='unavailable_upstream_pixels' if any(not x.get('pixels_available') for x in r['upstream_images']) else 'both_no_images' if not r['baseline_images'] and not r['upstream_images'] else 'not_comparable_single_correspondence_not_established'
 counts['mapped']+=1
 for k in ['text_exact','text_normalized_equal','ordered_options_exact','ordered_options_normalized_equal','correct_number_equal','correct_text_exact','correct_text_normalized_equal','question_position_equal','image_count_equal']:counts[k+'_yes' if r[k] else k+'_no']+=1
 if r['image_byte_hash_intersection']:counts['image_any_byte_hash_equal']+=1
 if not r['correct_text_normalized_equal']:disagreements.append(r)
 if not r['question_position_equal']:reorders.append({'baseline_id':b['id'],'upstream_number':j+1,'upstream_file':r['upstream_file']})
 rows.append(r)
summary=dict(counts)
summary.update(baseline_questions=len(B),upstream_questions=sum(map(len,chapters.values())),baseline_sections=len(sections),upstream_chapters=len(chapters),upstream_unmapped=sum(map(len,chapters.values()))-len(used),baseline_image_references=sum(len(b['images']) for b in B),upstream_image_references=sum(bool(u.get('image')) for us in chapters.values() for u in us),upstream_unique_referenced_images=len({u['image'] for us in chapters.values() for u in us if u.get('image')}),upstream_referenced_images_lfs_pointers=sum(v.get('lfs_pointer',False) for k,v in imgcache.items() if '/sirkostya/' in k),upstream_referenced_images_pixels_available=sum(v.get('pixels_available',False) for k,v in imgcache.items() if '/sirkostya/' in k))
report={'provenance':{'repo':'https://github.com/sirkostya009/pdr-tests','sha':subprocess.check_output(['git','-C',str(UP),'rev-parse','HEAD'],text=True).strip(),'commit_author_date':'2026-10-25T23:03:05+02:00','commit_committer_date':'2026-10-25T23:03:05+02:00','baseline_source':base['source'],'baseline_sha256':hashlib.sha256((ROOT/'data/pdr_anki_deck/data/questions.json').read_bytes()).hexdigest(),'upstream_dataset_version':'not declared in README/schema; commit identifies snapshot','source_provenance':'README identifies free Ukrainian road tests; no formal upstream dataset authority/order/date declared. JSON embeds legal links/explanations but these do not establish question-bank edition.'},'normalization':"NFKC; casefold; collapse whitespace; normalize curly apostrophes/backtick to apostrophe, en/em/minus dashes to hyphen; remove soft hyphens. No deletion of punctuation/words/numbers or fuzzy auto-confirmation.",'mapping_method':'Chapter identified by exact normalized content anchors (section51 excluded despite overlapping generic questions). Within chapter: unique normalized text+ordered options, then unique text, then unique options with text consistency; duplicate full signatures resolved by aligned chapter position. Ten remaining cases manually inspected using partial exact option anchors and established chapter sequence; no fuzzy-only mapping accepted. Reordered questions tracked explicitly.','summary':summary,'chapter_mapping':[{'baseline_section':sid,'baseline_name':next(s['name'] for s in base['sections'] if s['id']==sid),'upstream_chapter':mapping.get(sid),'baseline_count':len(bs),'upstream_count':len(chapters[mapping[sid]]) if sid in mapping else 0,'overlapping_normalized_pair_anchors':scores[sid][0][0] if sid in mapping else 0} for sid,bs in sections.items()],'answer_text_disagreements':disagreements,'question_reorders':reorders,'questions':rows,'upstream_unmapped':[],'limitations':['Git shallow clone log dates reflect snapshot commit, not individual dataset revision history.','All referenced upstream raster files in this checkout are Git LFS pointers; byte oid can be compared, actual pixels cannot.','Image count/reference differences alone do not establish missing/wrong diagrams because baseline is PDF-extracted and upstream may use composite/single illustrations.','A mapped counterpart confirms identity, not legal correctness/current official version. Manual mappings with image color differences need PDF visual checking.']}
json.dump(report,open(OUT/'sirkostya-comparison.json','w'),ensure_ascii=False,indent=2)
print('FINAL',json.dumps(summary));print('reorders',reorders);print('answers',[(r['baseline_id'],r['baseline_pdf_page']) for r in disagreements])
