---
name: development-review
description: Use to open or revisit a Hunk review in the task's terminal, read review comments, review an exact commit range, or land and deliver an approved change. Covers Herdr app and Rex tabs, working-tree and staged diffs, and the development workflow's WIP, Review Branch, and approval rules.
---

# Development review

This is the procedure behind the rules in the always-loaded development
workflow. Those rules still apply; this skill says how to carry them out. The
steps are the same on every machine. Only the delivery step depends on the
repository and machine; see [delivery](references/delivery.md).

Before driving Hunk, read its bundled guide in full:

```sh
hunk skill show hunk-review
```

The examples below use POSIX-shell variables. Set each input deliberately and
check every command's exit status before continuing; do not paste placeholders
or continue after a failed check. Run Git commands in the selected checkout.

## 1. Identify the exact review

For uncommitted changes, check both columns of `git status --short --branch`
in the requested checkout. Use the working-tree view for unstaged changes
and the staged view for index changes. When both have changes, tell the
user how to switch between them in the same Tool Tab. Verify the checkout
and the displayed changes.
The Review Branch and approval procedure below applies to committed snapshots.

For local work, the source must be the current `wip/<feature>` head and the
review name is the feature name. For externally authored code, choose a unique
review name and record the kind as **external**; do not create WIP or land it.
Both use the same read-only review procedure.

Require no staged, unstaged, or untracked changes and no merge, rebase,
cherry-pick, or revert in progress. Choose an explicit ancestor base; never
infer it from a default branch. Capture full object IDs and the canonical
checkout:

```sh
checkout=$(git rev-parse --show-toplevel)
base_oid=$(git rev-parse --verify "$review_base^{commit}")
head_oid=$(git rev-parse --verify 'HEAD^{commit}')
tree_oid=$(git rev-parse --verify 'HEAD^{tree}')
git merge-base --is-ancestor "$base_oid" "$head_oid"
git check-ref-format "refs/heads/review/$review_name"
```

Record the repository/checkout, local or external kind, source branch (if any),
review name, base/head/tree IDs, and validation results in the conversation.
Inspect any existing `review/<name>` ref and record its old ID before changing
it. Do not move a Review Branch checked out in any worktree or used by an open
review. A Review Branch is a snapshot marker, never a second working branch.

## 2. Open Neovim and Hunk

Use the workspace and host selected by the [development workflow](../../development-workflow.md#select-the-terminal-workspace).
For “open the review here,” use the calling Rex session or Herdr app space.
An explicit destination takes precedence. Use the selected workspace's guide
to resolve its native IDs. In Rex, set `rex_session="$REX_BLOCK"` for the
calling session, because a pane's full ID also names its session. For a named
session, the installed skill or `rex skill show` describes `rex ls --json`.

A request to open a tab or give a walkthrough authorizes showing that tab.
For background preparation, preserve the person's focus. Leave later tab
selections to the person.

For an ordinary file request, reuse a suitable Neovim host when its identity
and command route are known. A request for a "new tab" means a native terminal
tab running Neovim (a window in Rex or tmux), unless the user specifies a Neovim tab.
flatten.nvim handles editor handoff from its terminal tools, not discovery of
arbitrary editors in other tabs or panes. Opening a file does not start a
formal review.

For a review, use a Neovim host rooted in the selected checkout. Inspect
`hunk session list --json` before changing a checkout with an existing review
and again before launching Hunk. Keep one Hunk process per checkout across
both apps. Reuse the existing Tool Tab after verifying its checkout and input.
In Rex, check the saved window and block with `rex window ls -s "$rex_session" --json`.
In Herdr app, check the saved terminal with `hc get "$review_terminal" --json`
and match its space and tab in `herdr-app ls` on the window's machine.
If an existing review conflicts with the requested input or destination,
identify it and agree on a move or replacement before ending it. If Hunk has
exited, reopen it in its available Neovim host at the intended destination.
If both have closed, open the requested tab there.

In an identified Neovim host, `:HunkReview` selects working-tree changes,
`<leader>gD` selects staged changes, and `:HunkReview BASE HEAD` selects the
exact range. For a new working-tree review tab, set `tab_label='Hunk Review'`
and `hunk_command=HunkReview`. For an exact review, set
`tab_label="review/$review_name"` and `hunk_command="HunkReview $base_oid $head_oid"`
using the full resolved commit IDs. For a staged-only view, launch `nvim` in
the checkout and select `<leader>gD` in that editor.

- **Rex.** Use the `rex_session` selected above. Open the requested tab in the
  selected checkout. Rex starts the command from a login shell, which does not
  read `~/.zshrc`, so pass the editor variables explicitly; otherwise Hunk's
  edit key can open the system default editor.

  ```sh
  checkout=$(git rev-parse --show-toplevel) || exit
  rex window new -s "$rex_session" "$tab_label" -c "$checkout" \
    --env EDITOR=nvim --env VISUAL=nvim --env GIT_EDITOR=nvim --json -- \
    nvim -c "$hunk_command"
  ```

  For background preparation, add `--focus=false` before `--`. Keep the
  returned `.window_id` and `.block_ids[0]` with the Rex session ID.

  For a review on another Rex host, check `rex hosts check --json` and
  list its sessions with `rex -S "$host" ls --json`. Use the host's full
  label, its session ID, and its absolute checkout path. Change directory
  inside the remote command so a missing directory stops the launch.

  ```sh
  rex -S "$host" window new -s "$remote_session" "$tab_label" \
    --env EDITOR=nvim --env VISUAL=nvim --env GIT_EDITOR=nvim --json -- \
    sh -c 'cd -- "$1" && exec nvim -c "$2"' sh "$checkout" "$hunk_command"
  ```

  Run the Git checks and all `hunk session` queries on the host that runs
  Neovim.

- **Herdr app.** Use the [Herdr app skill](../herdr-app/SKILL.md) to launch
  `nvim -c "$hunk_command"` in the selected space and checkout. On the
  window's machine, use `herdr-app do tab.new` with `--name "$tab_label"`
  and the skill's argument array. Pass `--focus false` for background
  preparation. From a remote machine, use the skill's `hc run` recipe with
  the selected `herdr.space` label. Both routes pass `PATH` and set `EDITOR`,
  `VISUAL`, and `GIT_EDITOR` to `nvim`. Record the resulting tab and terminal.
- **Herdr TUI.** Create the tab without focus, then run Neovim in its pane:

  ```sh
  herdr tab create --workspace "$workspace_id" --cwd "$checkout" \
    --label "$tab_label" --no-focus
  herdr pane run "$pane_id" "nvim -c \"$hunk_command\""
  ```

  Read `result.tab.tab_id`, `result.tab.label`, and `result.root_pane.pane_id`
  from the first command's JSON. Apply the same `--session NAME` selector to
  every call when using a named server.

- **tmux or a plain terminal.** Use that environment's native window or pane
  and run the command from the checkout.

The configured Neovim adapter opens `hunk diff BASE...HEAD --watch --mode stack`.
It validates two full lowercase, same-length commit IDs. Repeating the range
toggles the existing Tool Tab. Changing the input replaces its Hunk process.
`<leader>gd` resumes the checkout's current review after Editor Handoff and
defaults to working-tree changes when none is running. Preserve live notes
before changing inputs. Hunk's `e` returns to this Neovim host.

## 3. Verify the session and publish the Review Branch

Inspect `hunk session list --json` until the intended session registers
(use a bounded wait, normally ten seconds). Verify that `cwd`, `repoRoot`,
and `sourceLabel` identify the selected checkout and that `inputKind` is
`vcs`. For a working-tree or staged view, verify the intended input and the
files shown with `hunk session get "$session_id" --json` and
`hunk session review "$session_id" --json`. This completes a request to open
the uncommitted diff.

For a committed snapshot, verify that structured `review.base` and
`review.head` equal the resolved full commit IDs. Stop if the structured
revision fields are missing, or on mismatch, ambiguity, unavailable
presentation, or timeout; close only a tab created by this failed attempt.

```sh
hunk session get "$session_id" --json
hunk session review "$session_id" --include-patch --include-notes --json
```

Check that the actual patch covers the intended full change set. Recheck the
checkout is clean at `head_oid`, its tree is `tree_oid`, and local WIP still
points there. Only then publish `refs/heads/review/$review_name` using
`git update-ref <ref> <head_oid> <previous_oid>`; use an empty previous-ID
argument for an absent ref. This compare-and-update must fail if the ref
changed during launch. Do not force it through a concurrent change.

Record the verified Hunk session ID and the native destination IDs alongside
the snapshot in the conversation. When ready, report the review's space or
workspace, tab or window label, and native IDs. If the environment provides
notifications, send one without changing focus; in Herdr TUI:

```sh
herdr notification show "Tab ready: $tab_label" \
  --body "Workspace $workspace_id, tab $tab_id" --sound done
```

For a requested walkthrough in Rex, use
`rex focus -s "$rex_session" "$review_block"` with the verified editor block
on the selected host.
If the user asks to show the session on a particular device, follow the Rex
skill's `session.select` client action with the verified session and window
IDs. In Herdr app, focus the verified editor on the window's machine with
`herdr-app do pane.focus --terminal "$review_terminal"`. In Herdr TUI use
`herdr tab focus`, and in tmux select the verified window and pane.
Then navigate inside the exact Hunk session.

```sh
hunk session navigate "$session_id" --file "$path" --new-line "$line" --json
```

Honor the requested comparison layout. Explain the behavior before and after
each important change, show the relevant validation evidence and its limits,
and give the user time to inspect before moving on.

## 4. Review and record findings

To read comments the user left in the live review, run
`hunk session comment list "$session_id" --type user --json`. Report the
comment text with its file and line or hunk when available.

Review the whole change set: correctness, failure paths, tests, scope, and
documentation that the change makes stale. Add every actionable finding to
that exact live session before asking the user for a decision:

```sh
hunk session comment add "$session_id" --file "$path" --new-line "$line" \
  --summary "$summary" --rationale "$rationale" --author "$author" --json
```

Use `--old-line` for removed code, and `hunk session comment apply` for a
batch. Keep HEAD, index, and files unchanged while review is open. Hunk notes
belong to its live process; conversation summaries must capture the findings
and decision needed for continuity, not assume notes survive process exit.

A review tab can exit while the conversation continues. Before asking for
approval or pointing the user to a review, run `hunk session get` for the
recorded session and confirm it is still live with the same base and head.
If it has exited, reopen the same snapshot (section 2), verify it again
(section 3), and re-add the recorded findings. Never ask for approval without
a live, verified review. After a restart, a resume, or a move to another
terminal workspace, do this for every open review you own without waiting to
be asked: open each in the background and tell the user where it is.

## 5. Adversarial review, only when asked

When the user asks for an adversarial review, have an independent reviewer try
to break the change rather than summarize it:

- Give the reviewer the checkout, the base and head IDs, the stated goal, and
  the project's validation commands, but not the author's reasoning or
  expected conclusions. Keep it read-only and forbid it from starting further
  agents.
- In Rex, use the harness's independent reviewer or, when the user wants
  a visible reviewer, launch the chosen agent in its own Rex tab rooted in
  the checkout. Keep the review pane available for the user. In Herdr app,
  use its reviewer template through the `herdr-app` skill. If an independent
  reviewer is unavailable, review cold yourself and say so.
- Ask it to look for incorrect behavior, unhandled failure paths, missing or
  misleading tests, scope beyond the request, and documentation drift, each
  with a concrete failing scenario.
- Verify each reported finding yourself before presenting it. Add confirmed
  findings to the live Hunk session, and report which were rejected and why.

## 6. Finish or revise the review

Hiding a Tool Tab, including with Neovim's `:tabclose`, leaves Hunk running.
To finish a review, preserve its notes, quit that Hunk process, and verify its
session is gone from `hunk session list --json`. Do not close a shared Neovim
host containing unrelated buffers or work.

A request to revise the current task authorizes ending its own review this way
before editing. Apply the requested changes as new WIP commits, then open and
verify the new snapshot for fresh approval. An unrelated or pending review
still needs its owner's decision before it is replaced. If another session
cannot establish the snapshot and approval from available conversation
evidence, perform a fresh review and obtain fresh approval.

## 7. Land the approved change

Land only on the existing local branch the user selected; it cannot be `wip/*`
or `review/*`. Use a checkout already on that target, with no Git operation
in progress. It should be clean. When it holds uncommitted changes that are
not part of this work, land there only as
[landing beside uncommitted changes](#landing-beside-uncommitted-changes)
describes. Do not reuse an open review's checkout before approval.
Derive one complete-feature imperative title from the feature name and
complete WIP history, following project commit rules.

Before changing the target, verify all of the following:

- The approval evidence names this local feature, exact base/head/tree, and
  Review Branch. External reviews cannot land.
- `refs/heads/wip/<feature>` and `refs/heads/review/<feature>` still equal the
  approved head, and that commit still has the approved tree. Any known
  movement since approval requires fresh review even if a ref was later moved
  back.
- The target contains the approved base (`git merge-base --is-ancestor`).
  Capture its current full HEAD ID; refuse a feature already contained in that
  history.
- `git merge-tree --write-tree "$target_oid" "$head_oid"` succeeds without
  conflicts. Capture its resulting tree. A failed preflight must not mutate
  the checkout; integrate the target into WIP, resolve and test there, then
  re-review.

Recheck target branch/HEAD, clean state, source refs, and approval immediately
before applying. In the target checkout, run:

```sh
git merge --squash --no-overwrite-ignore "$head_oid"
```

Require success, no unresolved files or unstaged changes, and `git write-tree`
equal to the preflight tree. Refuse an empty or already-applied change.
Recheck that HEAD is still `target_oid` and the reviewed refs and approval
remain valid, then run `git commit -m "$title"`. Verify the resulting commit
has exactly that target parent and expected tree and the checkout is clean.
If concurrent changes or unexpected results appear, stop and inspect; never
commit mixed state or discard human work. Do not solve conflicts in the
landing checkout or automatically reset after a failed operation; coordinate
recovery, then return integration work to WIP.

### Landing beside uncommitted changes

Uncommitted changes in the target checkout that are not part of this work stay
exactly as they are. Land beside them only when nothing is staged and none of
them is in a path the snapshot changes. Otherwise stop and coordinate.

```sh
git diff --cached --quiet
git diff --name-only "$target_oid" "$preflight_tree" > "$work_dir/landing-paths"
git status --porcelain --untracked-files=all > "$work_dir/status-before"
```

`$preflight_tree` is the tree `git merge-tree` produced above, so the list
holds only what landing changes, even when the target has moved past the
base. Compare the two lists; any path in both stops the landing. Keep the
lists in the task's working folder, not in the checkout. Record a
fingerprint of each listed uncommitted file, such as `git hash-object` of
its contents. Then land as above. `git merge --squash` refuses to overwrite
local changes. Read "no unstaged changes" and "the checkout is clean" as "no
changes except the recorded ones". Just before `git commit`, check that
`git diff --cached --name-only` lists exactly the landing paths, because
someone can stage a file in the meantime. After the commit, check that
`git status --porcelain --untracked-files=all` lists the same entries as
before and that every recorded file has the same fingerprint. If either
check fails, report what differs and change nothing more.

After landing, preserve the review findings and outcome in the conversation
and finish any remaining Hunk review owned by this task. Close its dedicated
review tab or window only if it contains no unrelated work. Leave WIP, the
Review Branch, and historical evidence intact.

## 8. Deliver, only when asked

Read [delivery](references/delivery.md) before submitting the landed change
for code review or opening a pull request.
