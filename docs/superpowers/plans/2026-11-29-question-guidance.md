# Supplemental question guidance implementation plan

> **For agentic workers:** Use executing-plans for application work and dispatching-parallel-agents for independent medical, safety and mechanics research.

**Goal:** Replace unhelpful missing-PDR notices with short Ukrainian explanations and relevant reliable sources after answering.

**Approved design:** User approved the proposal in chat: prioritize59 medical and80 general safety questions, then cover remaining questions without rule references. Keep PDR citations separate from educational material. Use primary sources or reputable institutional/manufacturer guidance; explicitly distinguish topic context from support for the precise answer and warn about conflicting outdated keys. Do not change grading.

**Architecture:** Independent versioned JSON guidance catalog with the same question-bank source and text guards as rule references. Every currently unlinked468 question has a reviewed outcome, including explicit unresolved cases. Existing answer-gated shared partial displays guidance in practice/exam/statistics. No database migration.

**Tech stack:** Rails/ERB, JSON, Minitest, offline audit task; temporary research material stays in ignored tmp/.

## Tasks

- [x] Read all selected questions and current sources in medical/safety/mechanics/legal-operation batches; save exact URLs and review notes.
- [x] Write failing tests for guarded lookup, classifications, safe links and answer-gated rendering.
- [x] Implement lookup/validation and shared guidance UI, preserving existing PDR rules and review flags.
- [x] Assemble all reviewed entries and source provenance; audit all468 outcomes and write a conflict/coverage report.
- [x] Run application tests, inspect output and review code/data before reporting completion.

## Review focus

- Old answer keys may conflict with current legal/medical sources; never silently present the old key as current advice.
- Foreign handbooks support driving technique, not Ukrainian legal requirements.
- Topic-only references must not be presented as proof of a precise numerical answer.
- No guidance or source links before answering, even through exam navigation.
- Different source edition or edited question must not inherit an association.
