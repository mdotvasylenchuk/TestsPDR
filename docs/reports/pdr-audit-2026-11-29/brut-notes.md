# Brut322 comparison audit

Pinned upstream: https://github.com/Brut322/pdr-test/tree/ee8f17b052d50475cd00156b21ca7b2f3cfe8cc1
Commit date: 2026-08-30T01:44:01+03:00. README claims dataset generated 2026-08-16 from official order 225 (2025-10-29), question PDF formed 2025-11-10 and answer PDF 2025-11-11. These dates are source claims, not independently verified here.

## Scope and method

Read-only audit of repository data and source; upstream code was not executed. The audit script is locally authored in /tmp. Compared every baseline record by official section/question number; Brut 33.1–33.7 map to official 33. No application files, DB writes or commits.

Baseline JSON SHA256: `2c80051833fc97c51c7164ad3e4b63e52d698f05da3df1f52041ccefeae0bf15`
Brut JSON SHA256: `8353562e0342a594ba26e929d8b720c5e4b20d04f167408c4995589d89d7a9e1`

- 2332/2332 questions match uniquely; no missing or duplicated mapped IDs. Baseline has 65 sections, Brut 71 because official section 33 splits into seven sign groups.
- All 2332 `legacyId` fields exactly equal mapped Brut IDs.
- Both have 7512 ordered options and 1168 ordered image references. No missing referenced files or image-count discrepancies.
- No correctIndex or correctNumber disagreement; all answer indices valid and equal correctNumber minus one. Seven manual overrides also match current Brut.
- Text: 1 exact and whitespace-normalized mismatch. Ordered options: 4 exact and whitespace-normalized mismatches. Normalization collapses existing whitespace only; it cannot fix missing spaces or spaces before punctuation.
- Correct option strings differ in two questions (1-47 and 35-18); selected option position agrees.
- 1168 image pairs: 1149 exact bytes; 1167 identical decoded RGB pixels; 18 additional files differ in container/encoding but decode identically. Exactly one substantive image mismatch, 17-3.
- Brut questions.js parses to exactly the same object as questions.json without executing JavaScript.

## Complete text and options discrepancy list

### 1-47 (baseline question PDF page 9)

Option 1:
- Baseline: Об’єктивна можливістьбачити дорожню обстановку з місця водія.
- Brut: Об’єктивна можливість бачитити дорожню обстановку з місця водія.

### 16.1-34 (baseline question PDF page 183)

Option 2:
- Baseline: Заборонено.
- Brut: Заборонено.».

### 35-18 (baseline question PDF page 365)

Option 3:
- Baseline: Не менше 25 метрів або 2 секунди .
- Brut: Не менше 25 метрів або 2 секунди.

### 35-68 (baseline question PDF page 375)

Option 1:
- Baseline: Подати звуковий сигнал перед початком руху .
- Brut: Подати звуковий сигнал перед початком руху.

### 46-3 (baseline question PDF page 452)

Question text:
- Baseline: Приогляді Вашогоавтомобіля необхідноюумовою є:
- Brut: При огляді Вашогоавтомобіля необхідноюумовою є:

## Image discrepancy and official-source inconsistency

### 17-3 (baseline PDF page 220)

Question: «По якій траєкторії повинен рухатися водій білого автомобіля?» Options: А; Б; А і Б. Both datasets select #2 (Б).

Baseline image `data/pdr_anki_deck/data/images/s17_q3_1.jpeg` is 870×349 and depicts a blue car at bottom approaching a right turn. It is byte-identical to baseline `s17_q2_1.jpeg` and Brut `images/s17_q2.jpeg`, SHA256 `306cc3e7751a9b203a5467d232e8a0d7cd0ea6c2afa187c8a81023bbe024317b`.

Brut `images/s17_q3.jpeg` is 600×216 and depicts a white car at upper right approaching a left turn. SHA256 `9036614f2d8de5217e87f96d59ba84d4857a28b671575811681417d21d955105`. No exact byte match exists in baseline images. Parent agent visually inspected official question PDF page 220 (`official-question-220.png`) and confirms that the official page itself repeats the blue-car illustration for question 3 despite asking about a white car. Baseline faithfully reproduces that PDF inconsistency; Brut uses a different white-car illustration. Do not label this an Anki import error or automatically replace the official illustration.

Evidence: [side-by-side](brut-17-3-comparison.png). dHash Hamming distance 13/64; rescaled RGB channel MAE 17.935. Visual examination confirms different car and trajectories.

## Provenance and independence limitations

`finalize_dataset.py` explicitly loads Brut, maps 33.* to 33, assigns `legacyId` and signGroup, and compares answers. It does **not** independently validate question text, ordered option strings, or images. Its dictionary construction would silently overwrite a mapped-key collision; this audit confirms no collision in the pinned dataset.

For questions with no OCR answer it copies Brut and sets `brut-only` (100 baseline records). Outside category B, if its OCR disagrees, it overwrites with Brut and sets `brut-unconfirmed` (25 baseline records). Thus current answer equality for these 125 records is inherited from Brut, not independent evidence. For the remaining records, statuses are 2041 `ocr+template+brut`, 159 `template+brut`, and 7 `manual`. These are recorded provenance statuses, not revalidated OCR runs.

Category B disagreements are flagged CONFLICT unless in overrides. All 7 current override values equal current Brut; baseline list: `15-75=1`, `33-8=4`, `33-244=5`, `35-149=1`, `37-49=4`, `43-28=1`, `48-77=1`. No answer disagreements remain to send for PDF adjudication, but checking these manual overrides tests provenance claims.

`NOTICE` says answers were cross-checked with Brut. README describes Brut as independent, but current baseline explicitly imports answers from it in the two branches above. Do not present a 100% agreement rate as full independent verification.

Brut README restricts MIT to site code and explicitly excludes official content in data/ and images/. Baseline NOTICE calls Brut MIT generally; direct content reuse needs consideration of the official source and baseline compilation attribution. This audit makes no legal conclusion.

## Machine-readable evidence

`brut-comparison.json` contains summary, every one of 2332 per-question comparisons (including empty differences), all 1168 image pairs with paths/hash/dimensions/metrics, source hashes and methods. `compare_brut.py` and `write_brut_notes.py` are audit-only local scripts.
