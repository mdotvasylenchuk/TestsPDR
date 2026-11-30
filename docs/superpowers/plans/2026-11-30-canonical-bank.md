# Canonical bank implementation plan

> Execute inline with superpowers:executing-plans; review the final change once.

**Goal:** Ship a ready-to-import audited bank and a simple README.
**Architecture:** Canonical JSON + frozen one-time data migration; stable source/question/option IDs.
**Tech stack:** Rails, PostgreSQL, JSON, Minitest.
**Spec:** ../specs/2026-11-30-canonical-bank-design.md

- [x] Write failing tests for canonical answers/statuses and legacy upgrade/history guards.
- [x] Embed 126 audited outcomes in JSON, refresh checksums and reference catalogs, remove runtime correction service/task.
- [x] Add frozen transactional migration for the known legacy checksum, accepting original or already-corrected grading.
- [x] Rewrite README for installation, update, deployment, features, checks and data attribution.
- [ ] Run tests/audits, review, commit and deploy.

Review focus: unknown editions fail closed; customized questions do not get overwritten; historical grading stays frozen; migration is skipped on empty/new databases; auxiliary source guards follow the new checksum.

## Verification ledger

Canonical dataset test first failed with 125 review flags instead of 2; migration test initially failed because the new migration did not exist. Final Rails run: 100 tests, 2631 assertions, no failures/errors/skips. Standalone units: 53 tests, 2228 assertions. JavaScript: 11 passing tests. All three offline bank/reference/guidance audits pass. Local db:migrate and ensure_imported pass; ensure_imported skips the already updated bank. Independent final review: no actionable findings. Parsed comparison confirms only the 126 historical answer/status outcomes changed.

Ruling: preserve the original one-space JSON formatting to keep the data diff focused. During local development its interim checksum was updated to the final serialization checksum; production has only the legacy checksum and follows the frozen migration.
