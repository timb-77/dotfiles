<!-- CODEGRAPH_START -->
## CodeGraph

In repositories indexed by CodeGraph (a `.codegraph/` directory exists at the repo root), reach for it BEFORE grep/find or reading files when you need to understand or locate code:

- **MCP tool** (when available): `codegraph_explore` answers most code questions in one call — the relevant symbols' verbatim source plus the call paths between them, including dynamic-dispatch hops grep can't follow. Name a file or symbol in the query to read its current line-numbered source. If it's listed but deferred, load it by name via tool search.
- **Shell** (always works): `codegraph explore "<symbol names or question>"` prints the same output.

If there is no `.codegraph/` directory, skip CodeGraph entirely — indexing is the user's decision.
<!-- CODEGRAPH_END -->

CodeGraph applies to GSD subagents too (researchers, pattern mapper, planner, executor, debugger): query it before grepping.

## GSD + Superpowers

GSD owns the workflow (project → phases → plans → state in `.planning/`); Superpowers supplies disciplines inside it. In a repo with `.planning/`, these rules take precedence over using-superpowers' "invoke any skill that might apply" rule.

1. **Routing.** `.planning/` exists → use GSD commands. No `.planning/` → Superpowers workflows (brainstorming, writing-plans, executing-plans) are fine.
2. **Planning.** `/gsd-discuss-phase` → `/gsd-plan-phase`. Do not use brainstorming or writing-plans in a GSD project; plans live in `.planning/phases/`, never `docs/plans/`.
3. **Execution.** `/gsd-execute-phase` dispatches GSD executors. Do not use subagent-driven-development or dispatching-parallel-agents there — never nest orchestrators. Small changes: `/gsd-quick`.
4. **TDD in executors.** gsd-executor and gsd-code-fixer load test-driven-development and verification-before-completion automatically (`agent_skills`). TDD applies to behavior changes. Config, docs, and generated code skip TDD — note it as a deviation in SUMMARY.md instead of stopping to ask. Executors cannot wait for answers.
5. **Bugs.** `/gsd-debug` (gsd-debugger loads systematic-debugging automatically). Route the fix through `/gsd-quick` (small) or a phase (large). Outside GSD projects, use systematic-debugging directly.
6. **Review — once.** `/gsd-execute-phase` already runs a code review before the verifier (`workflow.code_review`); do not add requesting-code-review on top. Use receiving-code-review to triage REVIEW.md findings before `/gsd-code-review --fix`. The `polish` skill runs only when the user asks for it; it never replaces or repeats GSD's code review.
7. **Finish** with `/gsd-ship` (or `/gsd-pr-branch`) so `.planning/` commits stay out of PRs.

