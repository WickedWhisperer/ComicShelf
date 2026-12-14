# GitHub Contribution Workflow Audit — Mihon and Komikku

**Audit date:** 14 December 2026  
**Repositories:** https://github.com/mihonapp/mihon and https://github.com/komikku-app/komikku  
**Purpose:** Establish a repeatable contribution, pull-request and review convention for ComicShelf.

> This is a sample-based audit of public PR metadata, descriptions, branch refs, submitted reviews and inline review threads. It describes observed practice in the sampled PRs, not a universal policy for every contributor or every PR. Adopt the useful patterns; do not blindly copy repository-specific rules.

## 1. Executive findings

Both projects favor focused changes and descriptions that let a reviewer understand the problem, implementation, verification and remaining risk without reconstructing the entire development conversation.

Komikku's recent small fixes are particularly concise and consistent: a conventional title, linked issue, explanation of the bug, one-file change summary, exact Gradle checks, and an explicit statement when device verification remains outstanding. Its PR descriptions also record subtle scope boundaries and rationale.

Mihon's more substantial reader/feature PRs provide deeper engineering context: summary, changes, automated tests, manual scenarios, limitations and follow-up work. Some preserve implementation decisions in a collapsible prompt/decision summary. This is useful for large agent-assisted changes but should not turn the PR body into an unfiltered transcript.

Both repositories use focused topic branches. Observed branch names include fix/border-crop, feat/reader-view-capture, 4-koma-reading-mode, fix/save-combined-page-folder, fix/backup-favorite-modified-at, and fix/manga-info-status-overflow. The naming is not perfectly uniform, so ComicShelf should adopt a more consistent convention rather than copy every variation.

Review evidence shows that inline automated findings can identify real correctness and maintenance issues. The important practice is to triage each finding, make a code change or explain why it is not applicable, and confirm that the review thread is resolved/outdated after the fix. Automated reviews remain supplemental.

## 2. Sampled pull requests

### 2.1 Mihon

| PR | Topic | Observed structure | Branch |
|---|---|---|---|
| [#4292 — Add a 4-Koma reading mode](https://github.com/mihonapp/mihon/pull/4292) | Medium-sized reader feature | Summary, Changes, Testing, Manual testing, Notes/limitations, Prompt summary | 4-koma-reading-mode |
| [#4425 — Crop borders in long strip modes again](https://github.com/mihonapp/mihon/pull/4425) | Reader regression fix | Problem/history explanation, algorithm restoration, collapsible Testing summary, Prompt summary | fix/border-crop |
| [#4426 — Save what the reader shows from the page actions](https://github.com/mihonapp/mihon/pull/4426) | Reader UI/feature | Behavior description in detailed bullets, collapsible Testing summary, device result, Prompt summary | feat/reader-view-capture |

**Mihon #4292** is the clearest feature template. It explains the user-visible mode, describes the renderer mapping and gutter detector, lists exact automated commands, gives a manual scenario checklist, and explicitly documents renderer limitations, image re-encoding and detection trade-offs. It also records how the implementation decision evolved. This makes the PR useful as both a review request and a durable engineering record.

**Mihon #4425** starts with the regression history and explains why the existing setting stopped affecting one rendering path. It names the restored algorithm and its safe behavior for mixed borders/HDR pages. Testing is collapsed to keep the main description readable, while still recording CI, unit-test coverage and physical-device validation.

**Mihon #4426** explains the interaction and output behavior in concrete terms: where the panel appears, how it closes, what the capture includes/excludes, output format and storage destination. Its test summary records an actual Galaxy A01 / Android 12 check and the resulting image dimensions. This is the level of evidence expected for reader UI/capture changes.

### 2.2 Komikku

| PR | Topic | Observed structure | Branch |
|---|---|---|---|
| [#2079 — Stamp favorite_modified_at when restoring a backup](https://github.com/komikku-app/komikku/pull/2079) | Backup correctness fix | Linked issue, bug mechanism, change summary, exact checks, unverified device scenario, rationale note | fix/backup-favorite-modified-at |
| [#2080 — Stop long status text overflowing the manga header row](https://github.com/komikku-app/komikku/pull/2080) | UI overflow fix | Linked issue, reproduction explanation, one-file change, exact checks, visual verification caveat, behavior note | fix/manga-info-status-overflow |
| [#2081 — Respect folder-per-manga when saving combined pages](https://github.com/komikku-app/komikku/pull/2081) | Reader save-path bug | Linked issue, difference between single/combined path, one-file change, exact checks, device caveat, explicit unaffected path | fix/save-combined-page-folder |

Komikku's recent small PRs are excellent models for narrow fixes. They explain the exact mismatch, identify the file/function changed, list formatting and compile checks individually, and do not pretend device validation happened. The Notes section captures important non-goals (for example, a separate share path remains untouched) and the reason for a design choice.

Other sampled Komikku feature PRs (for example [#1609 — Add manga blacklist](https://github.com/komikku-app/komikku/pull/1609)) include screenshots and a broader feature explanation. A repository PR template also asks contributors to include a summary/issue, test and self-review their code, check base themes and tablet mode for relevant UI changes, and provide images for visual changes.

## 3. PR title conventions

### Observed

- Komikku uses conventional prefixes and scopes consistently in the recent fixes: fix(reader): ..., fix(backup): ..., fix(manga): ....
- Mihon uses a mix of imperative natural-language titles and conventional-style titles. Branch naming also varies.
- Titles communicate the outcome rather than a generic activity such as “updates” or “changes”.

### ComicShelf standard

Use:

**<type>(<scope>): <specific outcome>**

Examples:

- fix(reader): prevent toolbar overflow on narrow screens
- perf(reader): reuse the CBZ archive across page requests
- feat(library): add issue-aware category filters
- docs(workflow): document PR and review conventions

Keep the scope meaningful and the outcome concise. Avoid vague titles, internal task IDs without context, and implementation details that do not communicate the result.

## 4. Branch naming and base-branch discipline

### Observed

The sample includes fix/ and feat/ prefixes, but also an unprefixed 4-koma-reading-mode. Branches are generally topic-specific and describe one change. Mihon examples may be contributed from forks; the head repository is not necessarily the upstream repository.

Komikku's three recent fix PRs each use an isolated fix/<slug> branch. The PRs target its master branch, while Mihon examples target main. The target branch name is repository-specific.

### ComicShelf standard

Use one of:

- feat/<scope>-<slug>
- fix/<scope>-<slug>
- perf/<scope>-<slug>
- refactor/<scope>-<slug>
- test/<scope>-<slug>
- docs/<slug>
- chore/<slug>

Default to one PR per coherent change. Avoid stacking. When a stack is necessary, document the dependency order and use the prerequisite feature branch as the base. Before retargeting, inspect the complete dependency graph and compare the target/head refs; never retarget merely to make a PR appear independent.

## 5. Description headings and what they achieve

The sampled PRs do not all use an identical heading set. The best recurring elements are:

- **Summary / opening problem explanation:** what behavior changes and why.
- **Changes:** the concrete code paths and design decisions.
- **Testing / Testing summary:** exact commands and results.
- **Manual testing:** user-visible scenarios actually exercised.
- **Notes / limitations:** edge cases, trade-offs, deferred work and unaffected paths.
- **Prompt summary / decision history:** optional context for substantial agent-assisted work.

Komikku's compact fixes often omit a separate “Problem” heading but still explain the old behavior and failure mechanism in the opening paragraphs. Mihon's more involved PRs benefit from explicit headings and a collapsible decision history.

### Required ComicShelf PR template

Use these headings in this order:

1. ## Summary
2. ## Problem
3. ## Changes
4. ## Testing
5. ## Manual verification
6. ## Limitations and follow-ups
7. ## Review notes

Link issues with Fixes #N or Relates to #N when applicable. If the root cause is not proven, label it as a hypothesis. In Testing, list exact commands and their pass/fail outcomes. In Manual verification, state the device/model/Android version and what was actually checked. If not tested, say so directly and list the remaining scenario. For UI changes, include before/after images. For performance claims, include measurements and workload details. A collapsible implementation/decision history is optional for complex work and must never replace the concise core sections.

## 6. Review and review-comment patterns

### Observed review activity

The sampled Mihon PRs #4292, #4425 and #4426 had no submitted review records or inline review threads at the time queried. This does not mean they had no informal discussion elsewhere; it only describes the review records returned for those PRs at the audit time.

The sampled Komikku PRs #2079, #2080 and #2081 had Sourcery review submissions and inline findings. The findings were concrete, actionable issues:

- **#2081:** capture the folder preference at the time Save is requested rather than reading a potentially changed value later inside the IO coroutine; keep the changed argument inside Komikku's ownership marker block.
- **#2079:** compute the favorite modification timestamp from the effective merged favorite state, preserve the newest matching local/backup timestamp and avoid using a removal timestamp for a retained favorite.
- **#2080:** constrain both status and source-name text so neither consumes the row width needed by the other; mark the Komikku-specific modifier with its ownership markers.

The queried inline threads were marked resolved after the changes. This demonstrates a useful review loop: actionable finding → code correction → updated head → resolved thread. A review submission marked COMMENTED is not an approval; distinguish comments, approvals and requested changes.

### ComicShelf review rules

1. Self-review the diff before requesting review: scope, accidental files, naming, error handling, lifecycle, tests, docs and compatibility.
2. Triage every inline comment. Fix it or reply with a specific reason and evidence.
3. Add regression tests for correctness findings where feasible.
4. Re-run focused tests and the full required CI after review-driven changes.
5. Re-check all threads and current head SHA before marking ready.
6. Resolve a thread only when the underlying issue is fixed or the reviewer accepts the explanation.
7. Treat automated review as supplemental. It cannot replace maintainers' review, project-specific tests or device checks.

## 7. Draft, ready-for-review and merge discipline

The sample includes both draft and non-draft PRs. Mihon #4425 and #4426 were drafts while work/device gates remained; Komikku #2079–#2081 were open for review with explicit device checks still called out. The status is therefore not a substitute for reading the stated verification requirements.

ComicShelf policy:

- **Draft:** implementation incomplete, CI pending/failing, review feedback not triaged, or required physical verification not done.
- **Ready for review:** implementation and self-review complete, CI green on the exact head, PR body accurate, and remaining manual gates explicitly documented and accepted for review.
- **Mergeable is not the same as approved or ready.** Check current base/head, mergeability, CI, reviews and unresolved threads.
- Do not claim device verification from CI. Keep a physical-device gate visible where Android-specific behavior is involved.
- Merge dependency stacks in prerequisite order, only after reviewing each branch's base relationship.

## 8. Repository-specific ownership markers

Komikku's AGENTS.md requires fork-specific Kotlin edits to be wrapped in // KMK --> / // KMK <-- markers, including nested markers when modifying upstream // SY or // EXH blocks. This protects local fork changes during upstream picks.

That is specific to Komikku's fork maintenance model. ComicShelf must not copy these markers into its Dart/Kotlin code without adopting a documented equivalent. The transferable principle is to make local ownership/divergence explicit when upstream synchronization could overwrite changes.

## 9. Practical ComicShelf checklist

Before opening a PR:

- [ ] One focused branch and coherent scope.
- [ ] Conventional title with type and scope.
- [ ] Linked issue when applicable.
- [ ] Summary explains user-visible/technical outcome.
- [ ] Problem/root cause distinguishes facts from hypotheses.
- [ ] Changes identify important files and design choices.
- [ ] Exact formatter, analyzer, focused test, full test and build results recorded.
- [ ] Manual Android checks recorded honestly, including device and OS.
- [ ] Screenshots/recordings included for visual changes.
- [ ] Limitations, non-goals and follow-ups are explicit.
- [ ] Self-review completed; no unrelated changes or secrets.

Before marking ready or merging:

- [ ] CI is green for the exact current head SHA.
- [ ] Correct base branch and dependency graph confirmed.
- [ ] All actionable review findings fixed or answered.
- [ ] Review threads resolved only after verification.
- [ ] Device verification completed or residual gate explicitly accepted.
- [ ] PR title/body reflect the final diff, not an earlier implementation.

## 10. Source links

### Mihon
- [#4292 — Add a 4-Koma reading mode](https://github.com/mihonapp/mihon/pull/4292)
- [#4425 — Crop borders in long strip modes again](https://github.com/mihonapp/mihon/pull/4425)
- [#4426 — Save what the reader shows from the page actions](https://github.com/mihonapp/mihon/pull/4426)

### Komikku
- [#2079 — Stamp favorite_modified_at when restoring a backup](https://github.com/komikku-app/komikku/pull/2079)
- [#2080 — Stop long status text overflowing the manga header row](https://github.com/komikku-app/komikku/pull/2080)
- [#2081 — Respect folder-per-manga when saving combined pages](https://github.com/komikku-app/komikku/pull/2081)
- [#1609 — Add manga blacklist (visual feature example)](https://github.com/komikku-app/komikku/pull/1609)
