import json,collections,hashlib
from pathlib import Path
root=Path('/Users/mykhailo/Desktop/projects/TestsPDR');tmp=Path('/tmp/pdr-audit-20261128');out=root/'docs/reports/pdr-audit-2026-11-29'
x=json.load(open(tmp/'official-cell-ledger.json'));rs=x['results'];base=json.load(open(root/'data/pdr_anki_deck/data/questions.json'));bmap={q['id']:q for q in base['questions']}
weak=json.load(open(tmp/'review-weak-ids.json'))
manual={id:1 for id in weak};manual.update({'16.1-7':2,'16.2-109':2,'23-20':2,'24-14':2,'33-14':3,'34-35':2,'53-1':2})
# Visual transcription of every answer row on the last, faint scan page.
last=[('53',32,[3,3,3,4,1,3,1,None]),('53',40,[2,3,2,3,1,3]),('54',1,[4,2,2,1,3,2,3,3]),('54',9,[3,4,3,3,3,1,3,3]),('54',17,[2,1,2,1,4,3,2,1]),('54',25,[2,3,1,4,1,3,2,4]),('54',33,[3,3,2,4]),('55',1,[3,2,3,2,3,3,4,1]),('55',9,[3,3,3,3,3,2,3,1]),('55',17,[3,3,3,4,4,3,3,2]),('55',25,[2,3,2,4,3,2]),('56',1,[2,5,1,3,3,3,2,2]),('56',9,[2,2,3,2,2,2,1,3]),('56',17,[1,2,2,3,3]),('57',1,[3,1,3,3,2]),('58',1,[3,3,2]),('59',1,[2,1,1,1,2,4,1]),('59',8,[3,1,1,3,3,2,1,1]),('60',1,[2,3,4,2,4,1,1,1]),('60',9,[3,4,1,3,3,1,1,4]),('60',17,[4,4]),('61',1,[1,1,1,2,3,3,3]),('62',1,[1,1,3,3,4,4,2,2]),('62',9,[3,1,1,4,4,1,1,1]),('63',1,[3,4,4,3,3,2,1,3]),('63',9,[3,3,3,2])]
for section,start,values in last:
 for i,value in enumerate(values):manual[f'{section}-{start+i}']=value
for r in rs:
 if r['id'] in manual:
  r['official_answer']=manual[r['id']];r['verification_method']='visual-cell-review' if r['table_page']<11 else 'visual-full-last-page'
 else:
  assert r['candidate_agrees'] and not r['ambiguous'],r['id']
  r['official_answer']=r['candidate'];r['verification_method']='independent-ocr-agrees'
 r['status']='unreadable' if r['official_answer'] is None else 'match' if r['official_answer']==r['baseline_answer'] else 'answer-mismatch'
 assert r['official_answer'] is None or 1<=r['official_answer']<=len(bmap[r['id']]['options'])
summary=dict(collections.Counter(r['status'] for r in rs));summary['questions']=len(rs);summary['visual_reviews']=sum(r['id']in manual for r in rs);summary['ocr_agrees_without_manual_review']=sum(r['id']not in manual for r in rs)
x.update(summary=summary,method='All 634 printed table rows / 5072 grid slots analyzed. Apple Vision full-page OCR plus Tesseract cell OCR modes 6/10/13. Printed question-number anchors, official section counts and visual exceptional layouts determine mapping; never answer values. All weak/disagreeing first-10-page crops and every last-page row visually reviewed. No inference from third-party answers for official verdicts.',manual_layout_overrides={'53-1':'column2; empty leading column1','56-17..21':'columns1..5','60-17..18':'columns1..2'},sources=json.load(open(tmp/'official-question-verification.json')))
(out/'official-answer-ledger.json').write_text(json.dumps(x,ensure_ascii=False,indent=2))
print('SUMMARY',summary)
print('MISMATCHES',[(r['id'],r['baseline_answer'],r['official_answer']) for r in rs if r['status']=='answer-mismatch'])
print('UNREADABLE',[r['id'] for r in rs if r['status']=='unreadable'])
assert summary.get('answer-mismatch')==1 and next(r for r in rs if r['status']=='answer-mismatch')['id']=='62-6'
entries=[]
for r in rs:
 q=bmap[r['id']]
 if q['verified'] in ['brut-only','brut-unconfirmed'] or r['id']=='17-3':
  review=r['official_answer'] is None or r['id']=='17-3'
  entries.append({'id':r['id'],'correct_number':None if review else r['official_answer'],'needs_review':review,'answer_table_page':r['table_page'],'question_pdf_page':q['page'],'reason':'Unreadable official answer digit, alternatives 1/4; no answer replacement' if r['official_answer'] is None else 'Official question says white car but official image repeats blue car; retain source image and flag review' if r['id']=='17-3' else 'Official answer 4 disagrees with original imported 1' if r['status']=='answer-mismatch' else 'Previously unconfirmed Anki answer now independently verified against official scan'})
manifest={'audited_on':'2026-11-29','source':{'repository':'https://github.com/punjet/PDRAnkiDeck','revision':'3970e81d5e24e86158d32d94507bc1c1e8e9a54b','dataset_sha256':hashlib.sha256((root/'data/pdr_anki_deck/data/questions.json').read_bytes()).hexdigest()},'official_pdf_sha256':{k:v for k,v in x['sources'].items() if k.endswith('_sha256')},'evidence':'docs/reports/pdr-audit-2026-11-29/REPORT.md','entries':entries}
(root/'data/pdr_official_corrections.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
print('CORRECTION ENTRIES',len(entries),'remaining review',sum(r['needs_review'] for r in entries))
