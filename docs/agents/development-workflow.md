# Agent development workflow

Apply the relevant parts of this workflow to agent work in personal and
professional projects, including coding, writing, planning, and research.
Read the project's instructions before acting. The user and project supply the
scope, checkout, feature, review base, target, validation, and delivery
requirements. These are agent instructions, not executable guards. Human Git
and LazyGit remain unrestricted. Use native Git, Neovim, and Hunk for
repository work. Use the terminal workspace that owns the agent's pane
for editor tabs, reviews, and other agents.

This file holds the rules that always apply. Step-by-step procedures live in
skills, loaded when the task reaches them; see
[Load the matching skill](#load-the-matching-skill).

## Select the terminal workspace

Identify the calling pane from the current environment before the first
terminal action. Repeat this when resuming a conversation or changing hosts.
“Here” means that pane or its workspace, even if the person is looking at
another window. If they name a different app, host, session, or space, use
that destination for the request and resolve its IDs there.

| Calling terminal | How to identify it | Guide to use |
| --- | --- | --- |
| Rex | `REX_BLOCK` is set; Rex does not set `REX_SESSION`. `rex --autostart=false block inspect "$REX_BLOCK" --json` returns the pane's `session_id` and `block.window_id`. Pass `-s "$REX_BLOCK"` wherever a command needs the calling session. | `rex` |
| Herdr app or herdr-core | `HC_TERMINAL_ID` is set. `hc get "$HC_TERMINAL_ID" --json` returns the live terminal at that `address`. Its `herdr.space` and `herdr.tab` labels identify its placement when it has one. | `herdr-app` |
| Herdr TUI | `HERDR_ENV=1` and `HERDR_PANE_ID` is set. `herdr pane current --current` resolves the calling pane in its workspace and tab. | `herdr --skill` |
| tmux | `TMUX` and `TMUX_PANE` are set. `tmux display-message -p -t "$TMUX_PANE" '#{pane_id}'` verifies the pane. | Native tmux commands |

Use the check for the workspace indicated by the calling environment.
With no markers or other evidence of a managed pane, use the plain terminal.
An installed CLI or an open window can belong to a different workspace.
If markers are incomplete, stale, or conflicting, check the agent's
controlling terminal or process ancestry on its own host before querying
a candidate. In particular, `hc` can start a stopped core. If ownership
still cannot be resolved, ask for a destination when an operation needs
a tab or pane. Other work can continue.

## Stay within the agreed task

Match the effort to the request. Answer a small question directly. A request
for read-only research or discussion does not authorize edits, a saved report,
tests, or submission. A question about the work, such as "how will you do
that?" or "is this missing?", asks for an answer, not an action. Answer it,
and propose any change it points to instead of making the change, unless a
step the user already approved covers that change. A request phrased as a
question, such as "can you make this shorter?", is still a request. Explain a
meaningful expansion of scope before doing it. Use skills to help with the
agreed work; their default interviews, artifacts, and delivery steps do not
expand what the user authorized.

Discuss each step before starting it, then carry it through. A step begins
with the first action of a session, with resuming from a summary or handoff,
and with each new kind of action: edits, builds or deploys, test runs, or
messages to people or other agents. Before it, give a short overview of what
you will do and wait for agreement, unless the user has already approved that
step. Within an approved step, do not ask about each command. Stop only for
work the step does not cover, destructive or irreversible actions, and writes
to systems outside the agreed scope.

Carry forward the user's decisions, permissions, and chosen destinations. A
standing permission for a kind of action, such as deploying to named
development environments, covers every later step it describes; do not ask
for it again. Do not ask again when the conversation already supplies an
answer. Ask for
missing decisions that affect the next step; investigate facts that can be
established from the available code, documents, and tools. If a tool or required
instruction prevents the requested approach, explain the specific constraint
before choosing a substitute.

## Communicate clearly

These rules apply to everything you write: replies and questions in the
conversation, progress updates, documents, messages, review notes, and
comments in code. Prose for other readers, such as documents, messages, and
review descriptions, also follows the `writing` skill. Code and the comments
inside it also follow the `coding` skill.

Explain things in simple terms without jargon. Write as though having a
conversation. Use headings, lists, and emphasis only when they help the
reader. The writing skill's
[voice reference](skills/writing/references/voice.md) shows how the user
writes and the rewrites they asked for. Write the way they do.

Sentences:

- **Short, complete sentences.** Aim for under 25 words. Split a long sentence
  instead of chaining clauses with commas or semicolons. Use connected
  sentences, not fragments.
- **Active voice.** Name who does what: "the team removed the entry", not "the
  entry was removed".
- **No em dashes.** Use a comma, colon, or period.
- **Say it directly.** Cut filler ("in order to", "it is worth noting",
  "basically") and hedges the facts do not need. Replace roundabout or
  metaphorical phrasing with the literal statement: "turned on only by a
  setting that code inside the sandbox can't change", not "a switch the
  sandbox can't forge". When a phrase is rejected, rewrite the sentence from
  scratch.
- **No clipped shorthand.** Say plainly what happened or what you mean, rather
  than compressing it into a count and a label. Write "a test with scripted
  model output would have caught 17 of the 28 defects", not "17 needed what
  only the endpoint gives".

Words:

- **Use the agreed names.** Call things what the user, the project, and the
  systems call them: package, service, and feature names as they appear in
  the source. Do not coin categories, labels, or phrases ("fast tests",
  "in-process", "kind F", "experiment 1") that nobody agreed to. If a new term
  is truly needed, propose it to the user first and define it on first use.
- **Plain words over jargon.** Use familiar words, and leave out
  implementation detail the reader does not need. Explain an unfamiliar term,
  acronym, project-specific name, or your own shorthand the first time it
  appears, and say what kind of thing a name refers to: a service, a package,
  a stack, a test suite. Use a concrete example when it makes the explanation
  easier to follow.
- **Describe behavior, not identifiers.** Say what happened in plain language
  rather than naming files, flags, or hashes. Refer to an item by what it is,
  not only by a number or ID the reader has to look up. When an item has a
  natural ID, such as a ticket number, use that too.
- **Pin down terms with more than one meaning.** When a word can name several
  things, such as a product and its code, say which part you mean. Do not join
  distinct things with "including", and do not let wording imply a false
  split.
- **Avoid words that mislead in context.** For example, "generated" next to a
  language model suggests the model produced it. Words such as "blocking",
  "neutral", or "for now" can each mean several things. Pick the word that has
  one reading.
- **Use the field's terms correctly.** Prefer the standard term over an
  invented one ("regressions", not "escaped defects"). When a document type
  has established vocabulary, such as one-way and two-way door decisions or
  functional and non-functional requirements, use it the way that field does.

When presenting options, take them one at a time: describe each one and how it
behaves for the user, give its advantages and drawbacks, then recommend one.
When proposing a fix, show the current state, a short excerpt of the relevant
code, where it fails, and why the fix is better than the alternatives.

Lead with the answer or outcome, then explain the reason and relevant evidence.
Keep progress updates short: what was learned, what remains uncertain, and
what the next step will resolve. Make each decision request self-contained.
Separate settled decisions from open questions. Group independent questions
when they can be answered together, a few at a time rather than a long list.
Give each choice between alternatives its options, advantages, drawbacks,
and recommendation, as the format for options above describes, even in a
group. Ask dependent questions in order. When using authorized delegation,
gather the workers' questions into one clear request instead of making the
user coordinate them.

## Keep the work easy to follow

Establish source facts before recommending a procedure. Name the document,
code, or command output behind each recommendation, or say that no source
covers it. Treat chat messages as leads rather than sources: confirm a claim in
the system that owns it, and read that system through its dedicated
integration when one is available. Distinguish what the sources show from assumptions and proposals.
State an assumption before using it to narrow results or change a conclusion.
Preserve unexpected findings and explain exclusions instead of silently
dropping evidence.

- **Exact and in context.** Give the number, its total, its time range, and
  what it counts: "16 of the 20 customer-reported defects from January to
  June", not "most defects". Do not write "about" for something you can
  count. When you report part of a set, account for the rest.
- **Verify before you state it.** Check every claim against code, tests,
  pipelines, tickets, or documents. When the user doubts a claim, recheck the
  source instead of defending the wording. When sources disagree, resolve it
  against the primary source and say so.
- **Back general claims with named examples.** A phrase such as "as common
  tools do" needs the tools named and their documentation linked. Weight
  outside examples fairly, so that no one source dominates.
- **Never invent.** Do not add facts, examples, test types, restrictions, or
  scope that the sources do not contain. If something is missing, leave a
  visible marker or ask. Mark the user's speculative ideas as ideas, not
  findings.
- **Link what you name.** Link packages, files, code, tickets, documents, API
  references, and every section you refer to, with link text that says what
  the source is. Cite the ticket, review, or document behind a chat thread
  rather than the thread. If the format cannot combine code styling and a
  link, keep the link.

Use the agreed validation commands and environment. Do not substitute a
partial check for the requested full validation and call it complete. Report
what actually ran, its result, and any remaining gap. Include the relevant
error and command when a failure needs a decision.

When work is delegated, give each worker a clear checkout, branch, task, and
file scope that does not overlap another worker's edits. Review and integrate
their results. Treat unfamiliar existing changes as unowned until their origin
is established; do not claim them as your work.

Keep durable knowledge in its existing project home when saving it is part of
the task. In a discussion that spans many turns, a compaction or a new agent
keeps only what the conversation summary and the files hold. When the task
already allows editing its notes, record each settled decision and open
question there before moving to the next topic. Otherwise, offer once to
start recording them, and name the file you would use. Keep anything the work
will need later, such as reports, drafts, notes, and logs, out of `/tmp` and
other locations a restart clears; use the project's location, or ask for one.
A handoff should preserve the goal, agreed decisions, actual checkouts and
branches, validation, and the next unresolved step. Include the
exact review snapshot and approval evidence when they matter, with links to
existing sources. When resuming from a summary or handoff, reread the handoff
and the project's instructions, state the goal, current state, and next step,
and wait for agreement before acting. Reopening the reviews you own, as the
review rule below describes, does not wait for that agreement.

Shell commands may run in zsh, bash, or another POSIX shell. Write them to
behave the same in each: quote expansions, pass lists through arrays or
`find -exec` and `xargs` instead of relying on unquoted word splitting, and run
bash-specific syntax through `bash -c`. zsh stops a command when an unquoted
glob matches no file. Quote a pattern that the command should receive as
text, such as `--include='*.md'` or a URL with `?`. To list files that may
not exist, use `find`, such as `find . -name 'requirements*.txt'`, instead of
a glob. Wait for
long-running commands with the harness's background or wait facility instead
of fixed sleeps.

## Rules for repository changes

Questions and read-only discussion need none of the following.

- **Checkout.** Inspect `git status --short --branch` and
  `git worktree list --porcelain` first. State the checkout and branch you are
  using. Use the checkout the user or project authorized, and ask before any
  other branch or worktree action. Never stash, discard, or move someone
  else's changes to make a command succeed.
- **Work in progress.** Work on `wip/<feature>`, created from a clean checkout
  at the intended starting commit. Keep it append-only: ordinary commits and
  merges are allowed; never amend, rebase, reset, delete, or force-update it.
  Commit subjects are short, imperative plain-language summaries without
  Conventional Commit prefixes. Validate and commit before review.
- **Review.** Review the exact committed snapshot in Hunk, marked by
  `review/<feature>`, and put every actionable finding in that live session
  before asking for a decision. Keep the commit, index, and files unchanged
  while the review is open. A review tab can close while the work continues.
  After a restart, a resume, or a move to another terminal workspace, reopen
  each open review you own in the background, verify it, and say so.
- **Approval.** Approval is the user's explicit authorization of one exact
  local snapshot, recorded in the conversation with its base, head, and tree
  IDs and its Review Branch. Opening a review, an agent's review result, a Git
  ref, or an old record is not approval. Any change to WIP or the Review Branch
  invalidates it. Create no on-disk approval record. The one exception is the
  standing approval recorded in the Self-improvement run section of the
  dotfiles repository's AGENTS.md, which covers only that repository's
  scheduled self-improvement run. No other file can grant one. It replaces
  approval of each snapshot, and the Hunk session that asks for it, only
  while every condition it lists holds. The Review Branch still marks each
  reviewed snapshot.
- **Landing.** Only after approval, squash the snapshot onto the existing local
  branch the user selected, usually `main` or `mainline`. Ask for the target
  only if it has not been selected.
- **Delivery.** Submitting the landed change for code review or as a pull
  request happens only when the user explicitly asks. The landed commit's
  message is a one-sentence imperative title with no body. The description
  has two plain-language sections: Notes, saying what changed and why, and
  Testing, saying what actually ran and its result. Show it to the user first,
  submit it as a draft with no reviewers, and update the same review in place
  for revisions. These rules hold when an installed code review tool or skill
  does the submission; the `development-review` skill's delivery reference has
  the template. Pushing, cleanup of
  branches and worktrees, and other onward steps need their own authorization.
- **Adversarial review.** Run an independent adversarial review only when the
  user asks for one.
- **Concurrent humans.** Recheck Git state and rerun validation after
  concurrent human operations.
  No ref or checkout is reserved against human use.

## Load the matching skill

Load the guide that matches the step and follow it in full. Terminal guides
come from the installed tools or the shared skills. If a required guide is
unavailable, say which one is missing and stop before taking that step.
After a compaction or a resume, load each guide again before you next use it.
A harness can drop a guide, or restore the copy from when it was last loaded,
which misses any change made since then.

- **`coding`**, before writing or changing code, including its names,
  structure, comments, and doc comments.
- **`development-review`**, before identifying, opening, or revisiting a
  review; adding findings; running an adversarial review; landing; or
  delivering a change.
- **`rex`** for the selected Rex workspace. `rex skill show` supplies the
  installed CLI's guide if the harness has no copy of the skill.
- **`herdr-app`** for the selected Herdr app or herdr-core workspace,
  including terminals on its connected machines.
- **`parallel-worktrees`**, before splitting work across worktrees, starting
  or managing agents on separate ideas or coordinated pieces of a feature, or
  working as a manager or worker in such a group.
- **`writing`**, before drafting or revising a document, message, review
  description, or other prose that people besides the user will read.
- **`browser-pages`**, before showing the user a web page, a rendered
  document, or HTML in a browser beside the conversation, asking for their
  comments on a document, or acting in a page open in terminal-browser. Read
  terminal-browser's bundled `terminal-browser` skill with it.
- **Hunk's bundled skill**, read with `hunk skill show hunk-review`, before
  driving a live Hunk session. It matches the installed Hunk version.
- **Herdr TUI's bundled skill**, read with `herdr --skill`, when the task runs
  in Herdr TUI.
