"""Fetch Greenway's public rule catalog for analysis (requires beautifulsoup4).

Run from repository root. Raw HTML/statutory text stays in ignored tmp/;
build_manifest.py retains only selected URL metadata and our review explanations.
"""
from bs4 import BeautifulSoup
from pathlib import Path
import urllib.request,concurrent.futures,re,json,time,hashlib
root=Path('tmp/rule-mapping');root.mkdir(parents=True,exist_ok=True)
seed_path=root/'greenway-list-23.html'
if not seed_path.exists():
 with urllib.request.urlopen(urllib.request.Request('https://green-way.com.ua/uk/dovidniki/pdr/rozdil-23',headers={'User-Agent':'Mozilla/5.0'}),timeout=45) as response:
  seed_path.write_bytes(response.read())
seed=BeautifulSoup(seed_path.read_text(),'html.parser')
urls=sorted({a['href'] for a in seed.select('a[href]') if '/dovidniki/pdr/rozdil-' in a['href']})
def fetch(path):
 section=path.rsplit('-',1)[-1];cache=root/f'greenway-list-{section}.html'
 if not cache.exists():
  with urllib.request.urlopen(urllib.request.Request('https://green-way.com.ua'+path,headers={'User-Agent':'Mozilla/5.0'}),timeout=45) as r:cache.write_bytes(r.read())
 s=BeautifulSoup(cache.read_text(),'html.parser');rows=[]
 for element in s.select('div.paragraph[id]'):
  slug=element['id'].removeprefix('paragraph_');url=element.get('data-clipboard-text');text=element.find('div',class_='text',recursive=False)
  if not url or text is None:continue
  txt=text.get_text(' ',strip=True).replace('\xad','')
  labelnode=text.find(class_='pdd-red');label=labelnode.get_text(' ',strip=True) if labelnode else ''
  if '_' in slug and re.fullmatch('[a-z]+',slug.rsplit('_',1)[-1]):label=section+'.'+slug.split('_')[0]+'. '+label
  # Catalog keys identify Greenway routes, which differ from PDR chapter numbers for signs.
  rows.append({'key':section+':'+slug,'site_section':section,'slug':slug,'label_hint':label,'url':'https://green-way.com.ua/uk'+url,'text':txt})
 print('section',section,'paragraphs',len(rows),flush=True)
 return {'site_section':section,'title':s.h1.get_text(' ',strip=True) if s.h1 else '', 'source_url':'https://green-way.com.ua'+path,'html_sha256':hashlib.sha256(cache.read_bytes()).hexdigest(),'rules':rows}
with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:sections=list(pool.map(fetch,urls))
(root/'greenway-catalog.json').write_text(json.dumps({'fetched_on':'2026-11-29','sections':sections,'rules':{r['key']:r for s in sections for r in s['rules']}},ensure_ascii=False,indent=2))
print('TOTAL',sum(len(s['rules']) for s in sections),flush=True)
