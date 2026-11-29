# Question rule references implementation plan

> **For agentic workers:** Use executing-plans for application changes; independent content batches use dispatching-parallel-agents.

**Goal:** Associate all 2332 questions with precise Greenway PDR points, showing references only after an answer.

**Architecture:** Versioned, reviewed JSON associations and a small URL catalog, guarded by source revision/checksum and question text. No database migration or changes to grading. One shared partial for practice, exam review and statistics.

**Tech Stack:** Rails, ERB, JSON, Minitest; temporary Python tools for source analysis.

**Spec:** User request in this chat; show references after answering. Several rules may apply; medical, mechanical and other-law questions may have no direct PDR rule.

## Constraints and review focus

- Work on main, as explicitly requested earlier.
- Never infer rule URLs from PDR numbering: Greenway sign and marking routes differ.
- Existing upstream legal references are candidates requiring substantive review.
- Hide all references and explanations before answering, including exam navigation.
- Do not attach references to another edition or edited question.
- Persist reasons for outside-PDR and uncertain cases; do not fabricate references.
- Keep only URL metadata and our explanations, not Greenway illustrations/commentary.

## Tasks

- [x] Review all questions in independent chapter batches, refine to subpoints and validate coverage. All1168 images visually reviewed; seven unresolved cases explicitly unlinked.
- [x] Write failing service/rendering tests for source guards, several references and answer visibility.
- [x] Implement source-guarded lookup and shared after-answer partial.
- [x] Assemble manifest/catalog and produce coverage/uncertainty report with provenance. User authorized alternative providers; 88 exact official Rada anchors replace unconfirmed or absent Greenway points.
- [x] Run Rails and standalone tests; inspect local browser before/after answer and exam review.
