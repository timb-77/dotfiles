<!-- CODEGRAPH_START -->
## CodeGraph

In repositories indexed by CodeGraph (a `.codegraph/` directory exists at the repo root), reach for it BEFORE grep/find or reading files when you need to understand or locate code:

- **MCP tool** (when available): `codegraph_explore` answers most code questions in one call — the relevant symbols' verbatim source plus the call paths between them, including dynamic-dispatch hops grep can't follow. Name a file or symbol in the query to read its current line-numbered source. If it's listed but deferred, load it by name via tool search.
- **Shell** (always works): `codegraph explore "<symbol names or question>"` prints the same output.

If there is no `.codegraph/` directory, skip CodeGraph entirely — indexing is the user's decision.
<!-- CODEGRAPH_END -->

## GSD + Superpowers integration

This project uses GSD (macro: project → phases → plans → state in .planning/) and Superpowers (micro: TDD, debugging, review per task). Follow these rules:

1. Routing: if .planning/ exists, GSD owns the workflow. Use Superpowers brainstorming / writing-plans / executing-plans ONLY for standalone work with no .planning/ directory.
2. Planning: use /gsd:discuss-phase and /gsd:plan-phase. Do NOT invoke the Superpowers brainstorming or writing-plans skills inside a GSD phase.  Plans live in .planning/phases/, never in docs/plans/.
3. Execution: /gsd:execute-phase spawns GSD executors. Do NOT invoke subagent-driven-development or dispatching-parallel-agents inside a GSD execute-phase. Never nest orchestrators.
4. Inside each GSD executor task, APPLY these Superpowers disciplines: test-driven-development (tests before implementation), verification-before-completion (prove it works before marking done), using-git-worktrees only if the task explicitly calls for isolation.
5. Bugs: always run systematic-debugging FIRST, then route the fix through /gsd:quick (small) or a GSD phase (large).
6. After /gsd:verify-work on each phase, run requesting-code-review.  Use receiving-code-review to triage the feedback before acting on it.
7. Finish with /gsd:ship (or /gsd:pr-branch) so .planning/ stays out of PRs.

