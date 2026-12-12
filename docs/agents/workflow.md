# Engineering workflow

## Purpose and authority

Use this workflow to make work traceable across Codex sessions without imposing unnecessary process on contributors. Matt Pocock's skills supply engineering methods; this document sets repository-specific phase boundaries, deliverables and authorization rules. Apply a skill within these boundaries rather than automatically following it into another phase. If instructions conflict, surface the conflict and follow applicable higher-priority instructions and repository contribution requirements. Never bypass execution-mode or tool restrictions.

Read the applicable `AGENTS.md`, contribution requirements and the configured issue tracker, triage mapping and domain documentation before work. Use the configured tracker for shared work; local records do not replace it. Human contributors need not install AI skills or maintain private scratch records.

## Work records

Create or reuse a local record for every requested code or documentation change, including small fixes, unless the user explicitly opts out. Read-only questions and exploratory discussions that do not propose a change need no record. Use:

- `.scratch/bugs/<work-id>/` for defects.
- `.scratch/features/<work-id>/` for features, refactors and other changes.

Use a descriptive kebab-case ID, optionally prefixed by the associated issue number. Reuse the ID across sessions and, where practical, branch names. When the user references a work ID, title, issue number or path, locate the existing record and read it before resuming. Ask only if the intended record cannot be identified reliably. Check that previous findings still apply to the current codebase.

Use `plan.md` for an actionable proposed approach, even for small changes. Use `diagnosis.md` for nontrivial investigations. Add `spec.md`, `verification.md`, `review.md` and `retro.md` only when they provide useful separation; otherwise keep results in the existing plan or diagnosis. Do not generate empty documents or duplicate a shared specification; link to it instead. For a small change, a single short `plan.md` is sufficient.

Record the work ID, current status, base branch and commit SHA (when available), relevant issue or spec, and approval state in the primary record. Suggested statuses: proposed, approved, implementing, awaiting-verification, reviewing, ready, deferred, completed. Update the record at phase transitions, including material deviations, outstanding checks, final commit references and PR references. Preserve the approved plan and record amendments separately rather than silently rewriting the original agreement.

Keep `.scratch/` out of commits using the repository's ignore rules or local Git exclusions. Do not delete existing records when work finishes. Scratch is local working history, not a shared archive: promote significant decisions and findings to durable issues, PR descriptions, tests or domain documentation where appropriate. Local records are not automatically backed up or shared between worktrees.

## Phase selection and authorization

Choose the lightest workflow consistent with the risk and complexity of the change. Briefly state the phase and proposed scope at the start. A direct request to implement a clearly scoped change authorizes implementation within that scope; do not add a redundant approval gate. A request to diagnose, design, or plan alone does not authorize a fix. Explicit invocation of an implementation skill authorizes implementation of the identified, agreed work, not publication or scope expansion. Resolve ambiguity before making permanent changes.

| Skill or action | Default phase | Default stopping point |
|---|---|---|
| `diagnosing-bugs` | Diagnosis and planning | Evidence, likely or confirmed cause, proposed next step |
| `grill-with-docs` | Design and planning | Agreed decisions and proposed plan, or outstanding questions |
| `wayfinder` | Strategic planning | Roadmap and unresolved decisions |
| `to-spec` | Specification | Specification in the configured tracker or authorized local location |
| `to-tickets` | Decomposition | Linked, scoped work items in the configured tracker |
| `tdd` | Implementation | Tested implementation within approved scope |
| `implement`, `implement-spec` | Implementation | Skill-required implementation, checks, review and applicable local commits |
| `awaiting-verification` (if installed) | Suspension and checkpoint publication | Saved handoff and checkpoint branch; manual verification remains pending |
| `code-review` | Review | Findings and evidence, no automatic remediation |
| Native `/review` | Independent review | Findings |
| `defer-finding` (if installed) | Follow-up tracking | Recorded issue or local record |
| `retro` | Retrospective | Lessons and proposed process improvements |
| `commit-and-push` (if installed) | Finalization | Verified contribution committed and pushed; no automatic PR |
| `pr` | PR preparation | PR description; publication only if authorized |

These are local workflow boundaries, not claims about the default behavior of third-party skills. Implementation skills may perform their built-in testing, review and committing steps without extra approval for each step. Do not repeat those steps unnecessarily. Do not automatically invoke an additional user-invoked workflow skill unless authorized; recommend it instead.

## Planning (independent of native Plan Mode)

Planning is an engineering phase, not a client collaboration mode. It can be conducted in Default Mode. Native `/plan` is optional and its restrictions always apply; never claim to toggle it through a skill.

During planning, inspect code, tests and docs; evaluate alternatives; conduct design interviews; perform safe experiments; write scratch records; and update relevant domain documentation or ADRs where justified. Do not implement the solution, make permanent source or test changes, refactor unrelated code, commit implementation changes, push or open a PR. For diagnosis only, temporary instrumentation or reproduction tests are permitted when necessary in the active execution mode. Identify those changes and remove them safely or explicitly account for them before implementation. Never remove unrelated user changes.

For `diagnosing-bugs`, capture symptoms, expected behavior, reproduction, evidence, hypotheses, root cause confidence, affected components and remaining uncertainties. Do not claim a root cause is confirmed without evidence. Stop before a permanent fix unless the user also authorized implementation.

For `grill-with-docs`, resolve design questions using repository evidence before asking the user, record agreed terminology and significant architectural decisions as appropriate, and capture the proposed approach locally. Do not interpret agreement with one design decision as permission to implement. If the session remains unresolved, report open questions rather than inventing an actionable plan.

When an actionable plan exists:

1. Save it as `plan.md` in the work directory, marking it proposed unless already authorized.
2. Present the same plan as readable, rendered Markdown in the conversation (not a fenced code dump). Include the saved path, assumptions and outstanding decisions. For larger plans, show the substantive proposal and link or refer to the complete file; do not omit material decisions from the approval request.
3. State whether implementation files changed, including temporary diagnostics.
4. Request implementation approval and stop, unless the user already explicitly authorized implementation.

Do not simulate the native Plan Mode approval UI or promise a clickable approval prompt. If native Plan Mode or other restrictions prohibit writing the plan, present it in the conversation, report that it has not been saved, and persist it before implementation once writes are permitted. Never claim an artifact exists unless it was actually written.

### Plan template (scale to the task)

```markdown
# Change title

Status: proposed | approved
Work ID:
Base branch / commit:
Related issue or specification:

## Objective and expected behavior

## Findings and constraints

## Proposed implementation

## Acceptance criteria and verification

## Risks, uncertainties and out of scope
```

For small changes, a few lines covering objective, approach and verification are enough. Record approval and amendments when applicable. If implementation was already directly authorized, record that authorization and proceed.

## Implementation and Git

Implement against the approved plan, specification or directly authorized scope. Use TDD where practical for new or changed behavior: demonstrate a failing test for the intended reason, implement the smallest fix, then refactor while preserving behavior. Prefer observable behavior through public interfaces and existing test infrastructure. If a change is already implemented, add missing tests and verify it; do not undo working code merely to simulate test-first development. Report limitations when TDD or automated tests are impractical.

Use existing abstractions and dependencies. Obtain approval for material scope changes or unresolved architectural decisions. Work on a suitable feature branch according to repository conventions; do not commit directly to protected branches. Preserve unrelated user changes. Stage only relevant files, inspect the staged diff, follow commit conventions and required signing/DCO rules, and keep commits logically cohesive and independently buildable where feasible. Include relevant tests with their implementation. Local commits are allowed as part of authorized implementation unless the user says otherwise; do not bypass hooks or rewrite existing history without authorization.

## Verification

Run applicable build, test, formatting and lint checks. Where feasible, establish the baseline before changing code and demonstrate that regression tests fail on the baseline for the intended reason. Record commands, outcomes and relevant manual verification steps. Distinguish passed, failed, not run and awaiting-user checks. Do not claim manual or live verification without evidence or user confirmation. If required checks cannot be performed, disclose the limitation before finalization.

### Deferring manual verification

When the user explicitly elects to postpone manual or live verification, use `awaiting-verification` if installed and invoked. This is a suspension phase, not finalization. Invocation authorizes logical checkpoint commits and a normal push to the intended authorized development branch unless the user requests local-only preservation. Repository policies and execution restrictions still apply. Pending manual verification is deferred, not waived; no PR or merge is authorized.

Set the primary work record to `awaiting-verification` and create or update `verification.md`, even for a small change. Preserve the approved plan and diagnosis, implementation summary, automated check results, review findings and status, unresolved assumptions, and remaining manual scenarios. For each scenario record an identifier, prerequisites, reproduction steps, expected observable results, and relevant environment or client version where known. Record the base branch and SHA, implementation branch, exact checkpoint SHA, remote and actual push outcome. Identify the next phase and provide a copyable resumption prompt.

Run applicable automated checks before checkpoint publication; do not push if implementation is incomplete, automated checks fail, a required non-manual check is unresolved, or repository policy prohibits publication. Pending review or unresolved review findings may be preserved in an explicitly unready checkpoint where policy permits, but still block finalization. Preserve existing logical commits and unrelated working-tree changes. Use a dedicated non-default, non-protected development branch, verify the destination (the user's fork for external repositories), and never force-push or bypass hooks. If publication fails, report local-only preservation and its limitations. Do not automatically fix outstanding findings.

A pushed branch preserves code and tests, not ignored scratch records. Before recommending session archival, identify the current worktree and preserve the complete handoff in the main checkout's ignored scratch directory or another authorized persistent local location when needed. Verify the copy, do not overwrite conflicting records, and do not publish private records without authorization. Report the actual saved path and whether it survives removal of the current worktree. If no safe destination is available, warn the user not to remove the worktree until the records are backed up. Session archival is not itself authorization to delete a worktree.

### Resuming suspended work

When the user references a suspended work ID, issue, title or path, locate the existing records (including any persistent handoff location), read the plan, verification and review history, and identify the recorded branch and checkpoint revision. Check whether the branch or relevant code has changed. Present the remaining manual checklist and instructions for testing the intended revision. Do not automatically implement changes or switch a dirty worktree.

When the user reports manual verification results, record them per scenario with the tested revision and relevant environment when known. Confirm the revision actually used in the live application; merely checking out the recorded commit does not establish that it was loaded or tested. If the revision or scenarios tested are unclear, request clarification. Keep unperformed checks pending, document failures, and invalidate or repeat affected verification if relevant implementation changes. After all required verification passes, move to outstanding review/remediation or finalization as appropriate. Do not repeat completed phases unnecessarily or mark work completed before its actual outcome.

## Review and follow-up

Review the entire relevant diff against the intended base, not just the last commit. For `code-review`, load the work record and applicable standards, requirements and plan. Record findings with evidence, affected paths, severity if established, and whether the issue predates the contribution. A fresh session running native `/review` is useful for significant or risky changes, but not mandatory for every small change. If native review cannot update records, capture its findings afterward in a normal session.

Triage each actionable finding: fix-now, investigate, follow-up, accept or dismiss. Distinguish severity from whether it blocks completion. Recommend a disposition with rationale; do not automatically expand scope. Ordinary corrections within an already authorized implementation may be made as part of that implementation's built-in review loop. Standalone review stops at findings; wait for remediation authorization. An unmet explicit requirement may be blocking even if the underlying defect predates the current change.

When the user elects to defer a finding, use `defer-finding` if installed and explicitly invoked, or record it separately using the configured tracker and its canonical triage mapping. Use existing evidence, avoid duplicate issues, and do not investigate or implement deferred work. Do not create upstream issues in an external repository without authorization. Record the issue reference and disposition locally. Rerun affected checks and review substantive remediation.

## Retrospective

Use `retro` after difficult or significant work, preferably after review and remediation while the relevant session context is available. Capture lessons and concrete improvement proposals. Do not silently change project-wide policy or introduce unrelated fixes; obtain approval for changes outside the current scope. A separate retrospective is not required for routine fixes.

## Publication and definition of done

Before declaring work ready, ensure the approved requirements are satisfied, required verification is complete (or explicitly waived by the user where repository policy permits), other applicable checks have been run or limitations disclosed, blocking findings resolved, deferred findings recorded, and the diff and commit history contain no unrelated work. Deferring verification for a checkpoint is not a waiver and does not establish readiness. Update relevant shared documentation and the local work record.

Push only on explicit authorization; verify the remote and target branch first. Prepare PR descriptions using the repository template and configured workflow, referencing related issues and actual verification evidence. Do not create or merge a PR, force-push, or rewrite published history without explicit authorization. Record the actual publication outcome and references; do not equate local readiness with merging or acceptance.

## Phase completion report

At every standalone phase boundary, provide a concise report:

- Phase and outcome, including whether the work is proposed, approved, implemented or verified.
- Files created or modified, with local artifact paths and any source/test changes.
- Outstanding decisions, risks, failed or unperformed checks, and review findings as applicable.
- Recommended next action or skill, and whether approval is needed.

Stop at the authorized phase boundary. When the user authorizes multiple phases together, report important transitions and continue within that scope. For trivial changes, keep reports and records short; rigor should scale with risk, not the number of files generated.

## Finalization and Publication

When the user invokes commit-and-push, this constitutes explicit
authorization to create logical commits and push the completed
contribution to its intended remote branch.

Follow the commit-and-push skill when available.

Preserve existing logical commits and exclude unrelated changes
and local work records.

Do not proceed if required verification is incomplete or blocking
review findings remain unresolved. Use the separate `awaiting-verification`
suspension phase for an unready checkpoint; do not weaken normal
`commit-and-push` readiness requirements.

Publication does not authorize opening or merging a pull request.

After a successful push, update the corresponding work record
and recommend the pr skill when appropriate.