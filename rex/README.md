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
app state. Do not symlink that plist into this repository. Add an `init.lua`
when there are actual Lua settings to track.
