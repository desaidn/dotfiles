# Plannotator

Part of [dotfiles](../README.md).

[Plannotator](https://github.com/backnotprop/plannotator) is a review page for
plans and documents. You mark up the page, and Plannotator sends your comments
back to the agent. In this setup, its pages open in a
[terminal-browser](../terminal-browser/README.md) split beside the agent.
Code review stays in Hunk.

## Setup

`install.sh` installs Plannotator's latest release the way Plannotator
recommends. It runs Plannotator's own installer from
`https://plannotator.ai/install.sh`, without prompts and without the optional
extra skills. Where Claude Code is installed, it then adds the Plannotator
marketplace and plugin. Restart Claude Code afterwards to load the plugin.

A second run changes nothing when the `plannotator` command and its skills are
present. A minimal install, which has the command but no skills, is replaced
with the full one.

## What the install writes

Plannotator's installer writes these, and Plannotator owns and updates them:

| What | Where |
| --- | --- |
| The `plannotator` command | `~/.local/bin/plannotator` |
| Claude Code skills, including `/plannotator-annotate`, `/plannotator-last`, and `/plannotator-review` | `~/.claude/skills/` |
| The same commands for Codex and other agents | `~/.agents/skills/` |
| A Codex Stop hook that runs Plannotator's plan review | `~/.codex/hooks.json`, with hooks turned on in `~/.codex/config.toml` |
| OpenCode command files, on every machine | `~/.config/opencode/commands/` |
| Integrations for Pi, Gemini CLI, Kiro, Mistral Vibe, Qwen Code, and ZCode, when it finds them | That agent's settings folder |
| A terminal inside the annotate page, when Node is available | Installed with `plannotator install-runtime agent-terminal` |

`install.sh` adds the Claude Code plugin, which opens a plan review when
Claude leaves plan mode.

The commands you type in Claude Code:

| Command | What it opens |
| --- | --- |
| `/plannotator-annotate <file, folder, or URL>` | The file for you to mark up |
| `/plannotator-last` | The agent's last reply for you to mark up |
| `/plannotator-review` | Plannotator's code review; prefer Hunk for code |

Agents in any harness run `plannotator annotate` to ask for your comments on a
document, as the
[`browser-pages` skill](../docs/agents/skills/browser-pages/SKILL.md)
describes.

## Settings

The Fish and Zsh configurations set these variables:

| Variable | Value | Effect |
| --- | --- | --- |
| `PLANNOTATOR_BROWSER` | `~/.local/bin/show-page` | Opens pages beside the agent with [show-page](../terminal-browser/README.md#show-page) |
| `PLANNOTATOR_REMOTE` | `0` | Listens only on this machine, even in a shell reached over SSH |
| `PLANNOTATOR_SHARE` | `disabled` | Turns off share links, which can upload a plan |
| `NO_ANON_PING` | `1` | Turns off the daily usage ping and usage totals |

Without `PLANNOTATOR_REMOTE=0`, Plannotator treats an SSH session as remote and
listens on every network interface with no sign-in. Its
[environment variable reference](https://github.com/backnotprop/plannotator/blob/v0.29.42/apps/marketing/src/content/docs/reference/environment-variables.md)
describes each setting.

## Updating and removing

`plannotator update --check` reports a newer release, and `plannotator update`
installs it. Plannotator's installer also updates the Claude Code plugin when
it is installed. To update only the plugin, run
`claude plugin marketplace update plannotator` and
`claude plugin update plannotator@plannotator`. Restart Claude Code after
either one.

`uninstall.sh` leaves Plannotator in place, as it does every installed
package. `plannotator uninstall` removes what Plannotator's installer wrote.
