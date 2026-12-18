---
status: accepted
---

# Run adversarial review agents before each review

ADR 0016 kept adversarial review as something the user asks for. The user now wants every review tab to start with it. Reviewer agents look for problems, verifier agents reproduce each finding and reject the ones that are not real, and an implementer agent fixes what was confirmed. The user then reviews a change that has already been challenged, instead of finding its problems by hand.

A full review is more than some changes need, so the agent first asks the user to confirm a level: High, Medium, or Low. It recommends High for code and Medium for tooling, scripts, configuration, and documents. The reviewers' focus follows the kind of change. For code, reviewers run the change with inputs the author likely did not try. For the others, they check facts against their sources, read as the senior engineers who will review the change, and check the writing. These match the reviews the user had been asking for by hand in earlier document work.

The agents run before the tab opens. The implementer adds WIP commits, so running it while a review is open would change the snapshot the user is reading. Running first keeps the rule that the commit, index, and files stay unchanged while a review is open, and the user still approves the final snapshot as before.

Each agent starts fresh and does not see the author's reasoning or another agent's discussion, so it does not inherit the author's conclusions. A verifier confirms a finding only with a reproduction. It rejects a finding that does not reproduce, needs a state the code cannot reach, is a style preference that no rule states, predates the change, or would cost more complexity to fix than the problem costs. Before any verifier sees the findings, the agent running the review rejects any finding that would undo a decision the user made. The user asked for this filter so that fixes do not add complexity for problems that are not real.

Only the agent's own work is fixed. For externally authored code and for review pieces of a coordinated feature, confirmed findings become notes in the review. Fixes for a review piece go to the workstream that owns it. The agents run only the first time a committed snapshot opens, so working-tree and staged views, reopened reviews, and walkthroughs skip them. A revision reviews only what changed since the last review, not what a merge from the target brought in. The user can skip the agents for any review.

This amends ADR 0016's on-request adversarial review. The scheduled run of ADR 0018, with no one to ask, uses High and keeps its limit of three review rounds.
