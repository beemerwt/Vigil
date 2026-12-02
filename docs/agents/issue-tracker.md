# GitHub Issues

Track issues and specs in `beemerwt/Vigil`. Use `gh` with `--repo beemerwt/Vigil`.

- Publish a spec or ticket with `gh issue create --title "..." --body-file <file>`.
- Fetch a ticket with `gh issue view <number> --json number,title,body,labels,comments`. Use `gh issue list` with `--state` and `--label` to find tickets.
- Apply or remove labels with `gh issue edit <number> --add-label <label>` or `--remove-label <label>`.
- Record the resolution with `gh issue comment <number> --body-file <file>`, then close with `gh issue close <number>`.
- Link child issues with `gh issue create --parent <parent>` or `gh issue edit <parent> --add-sub-issue <child>`. If sub-issues are unavailable, add `Part of #<parent>` to the child body.
- Record dependencies with `gh issue create --blocked-by <number>` or `gh issue edit <child> --add-blocked-by <blocker>`. If native dependencies are unavailable, put `Blocked by: #<number>` in the child body. A ticket is unblocked when every blocker is closed.

## Pull requests as a triage surface

**PRs as a request surface: no.**

## Wayfinding

Use one issue labelled `wayfinder:map` for the map and link its tickets as child issues. Use `wayfinder:research`, `wayfinder:prototype`, `wayfinder:grilling`, or `wayfinder:task` for each ticket’s type. Select the first open, unassigned, unblocked child in map order. Claim it with `gh issue edit <number> --add-assignee @me`. To resolve it, comment with the answer, close the issue, and add a short summary and link to the map’s Decisions-so-far section. If sub-issues are unavailable, keep the ordered ticket list in the map body.
