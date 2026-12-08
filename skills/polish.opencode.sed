# Adapts tgc-skills' polish/SKILL.md (written for Claude Code) to OpenCode.
# install.sh requires every s-command below to change exactly one line; if upstream text
# changes under a new TGC_SKILLS_REF, the install aborts and this file needs a review.
#
# 1. OpenCode's general subagent type is "general", not "general-purpose".
s/one `general-purpose` subagent per lens/one `general` subagent per lens/
# 2. OpenCode's task tool has no per-call model parameter; both lenses use the session model.
s/^concurrently\. Run the correctness lens on the session model and the simplification lens$/concurrently. Run both lenses on the session model./
s/^with `model: sonnet`\. Give each the file list/Give each the file list/
# 3. Not installed as a plugin, so the command is /polish; tgc-skills' ship skill is not installed.
s#^direct `/tgc-skills:polish` invocation) or `tgc-skills:ship` invokes it\. Do not load this$#direct `/polish` invocation). Do not load this#
