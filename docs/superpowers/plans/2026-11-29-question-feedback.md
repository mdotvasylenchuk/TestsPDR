# Question feedback implementation plan

> **For agentic workers:** Use executing-plans; verify before committing and deploying.

**Goal:** Let users report a particular question to the user's Google Form.

**Design:** User chose Google Forms with screenshot uploads and mandatory Google sign-in. Contact email, name and problem are required; screenshot is optional, one image up to10MB. Question number, text and canonical app URL prefill a required context field. One shared link appears in practice, exam/learning and statistics, opens a new tab and discloses Google sign-in. No answers or private profile data are passed in the URL.

**Architecture:** A helper builds the published Forms URL with URL-encoded public question context; a shared partial provides the link. Google Forms stores responses and uploaded screenshots in the owner's account. No database or storage changes.

**Verified form:** Published respondent ID `1FAIpQLSche-H2eVIZmAv25dDw8qXXTWWZAURl7rDk0Iu_08YkAr5CpQ`; context field `entry.1185835923`, obtained from Google's prefill UI. Email collection is manual/required, one-response limit off, results summary off.

**Tech Stack:** Rails/ERB, Minitest, Google Forms editor through browser.

- [x] Configure and publish the user's existing form, preserving private responses.
- [x] Add failing tests for prefilled context, safe encoding and link availability before/after answers.
- [x] Implement helper/shared link in all three question views.
- [x] Verify rendered links, published form prefill, required fields and image-upload configuration; application tests pass. Browser verified all three required fields and rejection of empty submission; no test response was submitted.
- [ ] Commit/push main and verify Render deployment and live feedback link.
