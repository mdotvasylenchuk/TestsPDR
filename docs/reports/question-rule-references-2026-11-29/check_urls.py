import json,pathlib,urllib.request,concurrent.futures,gzip,hashlib
from bs4 import BeautifulSoup
base=pathlib.Path('tmp/rule-mapping');cat=json.loads((base/'greenway-catalog.json').read_text())['rules']
manifest=json.loads(pathlib.Path('data/question_rule_references.json').read_text())
keys=[k for k,v in manifest['rules'].items() if v['publisher']=='Greenway']
def check(key):
 url=cat[key]['url'];row={'key':key,'url':url}
 try:
  with urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'Mozilla/5.0'}),timeout=30) as r:row.update(status=r.status,final_url=r.url);b=r.read()
  if b[:2]==b'\x1f\x8b':b=gzip.decompress(b)
  s=BeautifulSoup(b,'html.parser');d=[json.loads(e.get_text()) for e in s.select('script[type="application/ld+json"]')];entity=next((x.get('mainEntity') for x in d if isinstance(x,dict) and x.get('mainEntity')),None)
  row['selected_route_matches']=bool(entity and entity.get('url','').split('/uk/')[-1]==url.split('/uk/')[-1]);row['headline']=entity.get('headline') if entity else None
 except Exception as e:row['error']=str(e)

 if not row.get('selected_route_matches'):print('CHECK',key,row.get('status'),row.get('error'),flush=True)
 return row
with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:out=list(pool.map(check,keys))
pathlib.Path('docs/reports/question-rule-references-2026-11-29/url-check.json').write_text(json.dumps({'checked_on':'2026-11-29','sample_not_full_crawl':False,'results':out},ensure_ascii=False,indent=2)+'\n')

print('TOTAL',len(out),'SELECTED_MATCH',sum(bool(r.get('selected_route_matches')) for r in out),flush=True)
