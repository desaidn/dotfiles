# terminal-browser

Part of [dotfiles](../README.md).

[terminal-browser](https://github.com/zenbu-labs/terminal-browser) is a
Chromium browser that draws inside a terminal pane. Agents use it to show you
a page next to the conversation: a rendered document, a web page their change
affects, or HTML they made to show a result. The
[`browser-pages` skill](../docs/agents/skills/browser-pages/SKILL.md) tells
agents when and how.

## Setup

`install.sh` installs the `terminal-browser` Homebrew cask on macOS and Linux
and links two files:

| Source | Target | Purpose |
| --- | --- | --- |
| `settings.json` | `~/.config/terminal-browser/settings.json` | Turns off usage reports and crash reports |
| `show-page` | `~/.local/bin/show-page` | Opens a page beside the calling pane |

`terminal-browser config set` writes through the link, so a setting you change
lands in this repository. terminal-browser keeps its keyboard shortcuts in
`shortcuts.json` next to the link, which stays local.

The first time terminal-browser runs, it links its own `terminal-browser`
skill into `~/.agents/skills` and `~/.claude/skills`. The links point into
Homebrew's folder for the installed version.

Version 0.19.0 is the validated baseline. The installer does not enforce a
minimum.

## show-page

`show-page URL` opens a page beside the terminal pane that runs it.
[Plannotator](../plannotator/README.md) uses it to open its review pages.

| Where it runs | What opens |
| --- | --- |
| A terminal tab that already has a browser | A new tab in that browser |
| Rex | A split to the right; focus stays on the calling pane |
| Herdr TUI, tmux, and the other terminals terminal-browser supports | A split that terminal-browser opens; focus moves to it |
| Rex without terminal-browser | The browser of the computer running the Rex app, through `rex open` |
| Herdr app and other terminals | The system browser |

terminal-browser has no Herdr app support, so Herdr app always uses the system
browser.

## Agent control on older Linux

Agent control means an agent clicking, typing, scrolling, and reading in an
open page with `terminal-browser action`. It runs the agent-browser helper
bundled with terminal-browser. On Linux, that helper needs version 2.35 or
newer of the GNU C Library (glibc), and fails with an error that names `GLIBC`
on an older host.

`install.sh` checks the version with `getconf GNU_LIBC_VERSION`. Below 2.35,
it installs Homebrew's `agent-browser` formula, which runs there. The formula
also links Homebrew's `node` and Python, so the installer unlinks them and
Mise's runtimes stay the only ones on PATH, as
[dependency ownership](../AGENTS.md#dependency-ownership) requires. The Fish
and Zsh configurations then point terminal-browser at it with
`TERMINAL_BROWSER_AGENT` whenever an `agent-browser` command is on PATH.

`terminal-browser action -- get title` confirms it works once a page is open.
macOS and newer Linux keep the bundled helper.

## Memory

A background process serves the open browsers. It starts with the first
browser and exits when the last one closes, which frees all of the memory.

Measured on Linux with terminal-browser 0.19.0, as the proportional set size
summed over all of its processes:

| Open | Memory |
| --- | --- |
| One browser on a static page | 415 MB |
| A second browser on the same page | 499 MB |
| A Plannotator tab added to the second browser | 587 to 618 MB |

Memory stayed flat over eight samples taken 15 seconds apart, and while an
agent scrolled a page 40 times. One earlier measurement reached 1.87 GB after
a Plannotator page had been open and in use for 32 minutes; its cause is
unknown. Check the total again during long sessions:

```sh
for pid in $(pgrep -x pixel); do awk '/^Pss:/ { print $2 }' "/proc/$pid/smaps_rollup"; done |
  awk '{ total += $1 } END { printf "%d MB\n", total / 1000 }'
```

## Security

Each browser listens on a local port for the Chrome DevTools Protocol, which
`terminal-browser action` uses. Any process on the machine can control the
browser through that port without signing in. Sign in only to sites you
would trust every process on the machine with.
