# Rex

Part of [dotfiles](../README.md).

In Rex, a project session holds tabs for the editor, Hunk reviews, and
agent terminals. Rex calls a tab a *window* and
a pane a *block*. See the [Rex documentation](https://www.superlogical.com/rex/docs).

## Setup

Install Rex separately on macOS. Open it and run `rex skill setup`
once per account to install Rex's agent skill and the hooks supported by
each harness. `rex skill status` shows which are installed. `rex skill show`
prints the guide for the installed CLI. JetBrains Mono comes from the
[macOS dependency setup](../AGENTS.md#homebrew-applications).

From the repository root, manually apply the tracked appearance preferences:

```sh
sh rex/macos.sh
```

| Preference                | Value                                |
| ------------------------- | ------------------------------------ |
| Terminal font             | JetBrains Mono, 14 pt; smoothing off |
| Dark theme                | Static Noir                          |
| Light theme               | Merino Light                         |
| Interface style           | `blendTheme`                         |
| Advanced customization    | On                                   |
| Window transparency       | 20% (80% opacity)                    |
| Pane glass                | On                                   |
| Pane density              | Comfortable                          |
| Tabs fill available space | Off                                  |

The script writes these values to the `com.superlogical.rex` macOS preferences
domain and leaves other preferences local. Quit and reopen Rex if the running
app does not pick up the change. The script does not restart it.

## Agent panes

Inside Rex, `REX_BLOCK` holds the calling pane's full ID; Rex does not set
`REX_SESSION`. A pane's ID also names its session, so pass `-s "$REX_BLOCK"`
where a command needs one. To find an agent in another split of the same tab,
read your window from `rex block inspect "$REX_BLOCK" --json`, list it with
`rex session inspect "$REX_BLOCK" --json`, then choose the other block in that
window. Use its full ID as `agent_block`. Inspect the prompt before
sending a requested message.

```sh
rex capture -s "$REX_BLOCK" -b "$agent_block" --trim | tail -n 15
rex send -s "$REX_BLOCK" -b "$agent_block" -- "$message" &&
  rex send-key -s "$REX_BLOCK" -b "$agent_block" enter
```

Capture the pane again to check that the agent received the message. When
the user names another host, find it with `rex hosts check --json` and list
its sessions with `rex -S "$host" ls --json`. Use paths and session IDs
from that host.

For a Hunk tab, use the [development-review skill](../docs/agents/skills/development-review/SKILL.md).
For worker sessions and background jobs, use the
[parallel-worktrees skill](../docs/agents/skills/parallel-worktrees/SKILL.md).

## Program resume

When the Rex server restarts, it restores every pane. It also starts the
program that ran in a pane again, if that program reported its resume command
through the [Program Resume Protocol](https://www.superlogical.com/rex/docs/build/program-resume)
and a [trust rule](https://www.superlogical.com/rex/docs/customize/resume-rules)
allows that command. Otherwise the pane comes back as a shell in the same
directory. See [Session Restore](https://www.superlogical.com/rex/docs/features/session-restore).

| Program       | What reports it                                                                                                              | Trust rule             |
| ------------- | ---------------------------------------------------------------------------------------------------------------------------- | ---------------------- |
| Claude Code   | [`agent-resume.sh`](agent-resume.sh), as well as Rex's own hook                                                              | Built in               |
| Codex         | Nothing. Codex removes the token at startup, and Codex 0.179 doesn't report itself                                           | Built in               |
| Neovim        | [`program_resume.lua`](../nvim/lua/custom/program_resume.lua); see [Neovim program resume](../nvim/README.md#program-resume) | [`init.lua`](init.lua) |
| lazygit, btop | Nothing. Rex finds them in the foreground when they were started without arguments                                           | [`init.lua`](init.lua) |

The installer links `init.lua` to `~/.config/rex/init.lua` and
`agent-resume.sh` to `~/.config/rex/agent-resume.sh`.

`agent-resume.sh` reports `claude --resume <id>` only once the session has a
transcript, which Claude Code writes after its first reply. Until then it
clears the record, because resuming a session without one only prints "No
conversation found". The record belongs to the outermost process that runs
directly under the pane's shell. Rex refuses a record from a program that runs
under anything but a shell, so when a `claude` command is a launcher that
starts Claude Code as a child, Rex's own hook alone doesn't resume it. Rex
prefers the launcher's record over the one from its child.

### Login shell

Rex starts a resumed program as a job at the first prompt of the account's
login shell. Keep zsh as the login shell, as macOS sets it. The
[zsh configuration](../zsh/.zshrc) replaces interactive zsh with fish before
that prompt, so it passes the program to fish instead. It reads the
program's arguments from `rex_argv`, a variable that Rex's zsh startup file
sets but doesn't document. If a Rex update renames it, panes come back as fish
in the saved directory, without the program. Fish runs the program with
[`__dotfiles_resume_program`](../fish/functions/__dotfiles_resume_program.fish),
which turns on full job control for it as Rex's own fish startup does. Rex
then sees the program in the foreground, which is how it finds lazygit and
btop again after the next restart.

### Claude Code hook

`install.sh` registers [`agent-resume.sh`](agent-resume.sh) in
`~/.claude/settings.json` for two Claude Code events, `SessionStart` and
`Stop`, unless an entry for an event already runs it. Each entry runs this
command:

```sh
/bin/sh -c '/bin/sh "$HOME/.config/rex/agent-resume.sh" 2>/dev/null || true'
```

The installer keeps the rest of the file and its key order. It stops before
changing any link if the file isn't a JSON object, and it leaves a symlinked
settings file alone. To use the hook with a symlinked file, add this entry to
both events' lists in the file it points to:

```json
{
  "hooks": [
    {
      "type": "command",
      "command": "/bin/sh -c '/bin/sh \"$HOME/.config/rex/agent-resume.sh\" 2>/dev/null || true'",
      "timeout": 5
    }
  ]
}
```

`uninstall.sh` removes the entries that run exactly this command, along with
any hook group, event, or `hooks` object that the removal leaves empty.

### Check what resumes

`rex config check` lists the trust rules in force. From inside a pane, list
that pane's records:

```sh
rex block call -b "$REX_BLOCK" program_resume_records
```

The record that a restart would start has `"chosen":true`, and a rule allows
it when it has `"trusted":true`. An untrusted record names the reason in
`untrusted_reason`.

## Configuration boundary

`macos.sh` is a temporary `defaults` workaround using preference keys, not a
documented stable Rex configuration API. The tracked values were checked
against this Mac's preferences with Rex 1.0.0 (build 2260). GUI preferences such as the font
live in macOS user defaults. Rex's
[`~/.config/rex/init.lua`](https://www.superlogical.com/rex/docs/customize/config)
handles keybindings, actions, and other Lua configuration. Support for putting
GUI settings in a configuration file is an
[accepted feature request](https://discord.com/channels/1546797889009881158/1556737365475598464).

Track only intentional preference overrides here, rather than the whole
`~/Library/Preferences/com.superlogical.rex.plist`, which also contains mutable
app state. Do not symlink that plist into this repository. The tracked
[`init.lua`](init.lua) holds only the [program resume](#program-resume) trust
rules; add other Lua settings there when there are real ones to track.
