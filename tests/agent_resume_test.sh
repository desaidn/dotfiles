#!/bin/sh
# Check rex/agent-resume.sh: report signing against the published examples in
# the Program Resume Protocol, hook input parsing, the owner lookup over fake
# Linux and macOS process tables, and the choice between a report and a clear.
# https://www.superlogical.com/rex/docs/build/program-resume#examples
#
# Usage: sh tests/agent_resume_test.sh

repo_root=$(cd "$(dirname "$0")/.." && pwd) || exit 1
script=$repo_root/rex/agent-resume.sh
# shellcheck source=SCRIPTDIR/../rex/agent-resume.sh
. "$script"

failures=0
ESC=$(printf '\033')
scratch=$(mktemp -d) || exit 1
trap 'rm -rf "$scratch"' EXIT

# Print PASS or FAIL for one check and count the failures.
# Arguments:
#   The check's name, the expected text, and the actual text.
expect() {
    if [ "$2" = "$3" ]; then
        printf 'PASS %s\n' "$1"
    else
        failures=$((failures + 1))
        printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3" >&2
    fi
}

# Print the owner that find_owner chooses from a process table.
# Arguments:
#   The process ID to start from, then the table's lines: pid, parent pid,
#   terminal, and program, as `ps -A -o pid= -o ppid= -o tty= -o comm=`
#   prints them.
owner_in() {
    start=$1
    shift
    printf '%s\n' "$@" | find_owner "$start" || echo none
}

OSC7577_TOKEN=dummy-token-replace-me

expect 'encodes each argument as base64 joined by commas' \
    'cmVzdW1lLXdyYXA=,c3No,ZGV2Ym94' \
    "$(encode_argv resume-wrap ssh devbox)"

expect 'signs the protocol example for a wrapper' \
    "$ESC]7577;pid=90412:time=1795543200:argv=cmVzdW1lLXdyYXA=,c3No,ZGV2Ym94:mac=e76149d0ba54a83570ffab0583867dacdfa23928ba9d18604f0badea88b62b65$ESC\\" \
    "$(report 90412 1795543200 resume-wrap ssh devbox)"

expect 'signs the protocol example for a Neovim session' \
    "$ESC]7577;pid=74877:time=1795543200:argv=bnZpbQ==,LVM=,L2hvbWUvdXNlci8ubG9jYWwvc3RhdGUvbnZpbS9zZXNzaW9ucy84ZjJjMWQudmlt:mac=9dbb99bfb856749a87563839d7ce9062818d78cf25909db93f309e0cd3b1909b$ESC\\" \
    "$(report 74877 1795543200 nvim -S /home/user/.local/state/nvim/sessions/8f2c1d.vim)"

expect 'signs the protocol example that clears a record' \
    "$ESC]7577;pid=74877:time=1795543200:clear=1:mac=c30603369f98fef581a4098be889175b0c74f0641e49f8b25f4326cb38f97c93$ESC\\" \
    "$(clear_record 74877 1795543200)"

uuid=3c3ebeaf-8fec-43fc-8ad8-2b29392f4eb1
expect 'reads the session ID from compact hook input' "$uuid" \
    "$(printf '{"session_id":"%s","source":"startup"}' "$uuid" | session_id)"
expect 'reads the session ID from formatted hook input' "$uuid" \
    "$(printf '{\n  "cwd": "/x",\n  "session_id" : "%s"\n}\n' "$uuid" | session_id)"
expect 'rejects a session ID that is not a lowercase UUID' 'rejected' \
    "$(printf '{"session_id":"3C3EBEAF-8FEC-43FC-8AD8-2B29392F4EB1"}' | session_id || echo rejected)"
expect 'rejects hook input without a session ID' 'rejected' \
    "$(printf '{"cwd":"/x"}' | session_id || echo rejected)"
expect 'reads the first value with a key and ignores longer keys' '/a b/t.jsonl' \
    "$(printf '{"old_transcript_path":"/x","transcript_path":"/a b/t.jsonl","transcript_path":"/y"}' | json_string transcript_path)"
expect 'ignores a key inside an escaped string' 'rejected' \
    "$(printf '{"message":"say \\"session_id\\": \\"%s\\""}' "$uuid" | session_id || echo rejected)"

expect 'gives the record to a launcher above Claude Code on Linux' '300 pts/6' "$(owner_in 500 \
    '  500   400 ?        sh' \
    '  400   350 ?        sh' \
    '  350   300 pts/6    claude' \
    '  300   200 pts/6    claude' \
    '  200   100 pts/6    fish' \
    '  100     1 ?        rex')"
expect 'finds a version-named program and paths with spaces on macOS' '800 ttys003' "$(owner_in 900 \
    '900 850 ?? /bin/sh' \
    '850 800 ?? /bin/sh' \
    '800 700 ttys003 /Users/me/.local/share/claude/versions/2.1.3' \
    '700 600 ttys003 /opt/homebrew/bin/fish' \
    '600 1 ?? /Applications/Rex Helper.app/Contents/MacOS/rex')"
expect 'reads a login shell whose name starts with a dash' '800 ttys003' "$(owner_in 900 \
    '900 800 ?? /bin/sh' \
    '800 700 ttys003 claude' \
    '700 1 ttys003 -zsh')"
expect 'skips a shell started inside the terminal shell' '400 pts/2' "$(owner_in 500 \
    '500 400 pts/2 sh' \
    '400 300 pts/2 claude' \
    '300 200 pts/2 zsh' \
    '200 100 pts/2 fish' \
    '100 1 ? rex')"
expect 'gives the record to the nearest program under a shell' '600 pts/2' "$(owner_in 700 \
    '700 600 pts/2 sh' \
    '600 500 pts/2 claude' \
    '500 400 pts/2 zsh' \
    '400 300 pts/2 wrapper' \
    '300 1 pts/2 fish')"
expect 'leaves the record of the agent that started Claude Code alone' 'none' "$(owner_in 900 \
    '900 890 ? sh' \
    '890 880 ? sh' \
    '880 870 ? claude' \
    '870 860 ? zsh' \
    '860 300 pts/6 claude' \
    '300 200 pts/6 claude' \
    '200 100 pts/6 fish' \
    '100 1 ? rex')"
expect 'finds no owner without a terminal' 'none' "$(owner_in 500 \
    '500 400 ? sh' \
    '400 300 ? claude' \
    '300 1 ? fish')"
expect 'finds no owner without a shell above the agent' 'none' "$(owner_in 500 \
    '500 400 ? sh' \
    '400 300 pts/4 claude' \
    '300 1 ? launchd')"

# Run main with a fake process table, clock, and terminal, and print what it
# writes to the terminal.
# Arguments:
#   The hook input.
run_main() {
    : >"$scratch/terminal"
    printf '%s' "$1" | main
    cat "$scratch/terminal"
}
# shellcheck disable=SC2329 # main calls these fakes.
process_table() { printf '%s 400 ? sh\n400 300 pts/6 claude\n300 1 pts/6 fish\n' "$$"; }
# shellcheck disable=SC2329
terminal_device() { [ "$1" = pts/6 ] && printf '%s\n' "$scratch/terminal"; }
# shellcheck disable=SC2329
date() { printf '1795543200\n'; }

: >"$scratch/session.jsonl"
expect 'reports a session whose transcript exists' "$(report 400 1795543200 claude --resume "$uuid")" \
    "$(run_main "{\"session_id\":\"$uuid\",\"transcript_path\":\"$scratch/session.jsonl\"}")"
expect 'clears the record of a session without a transcript' "$(clear_record 400 1795543200)" \
    "$(run_main "{\"session_id\":\"$uuid\",\"transcript_path\":\"$scratch/missing.jsonl\"}")"
expect 'clears the record when the input names no transcript' "$(clear_record 400 1795543200)" \
    "$(run_main "{\"session_id\":\"$uuid\"}")"

unset -f process_table terminal_device date
expect 'does nothing without a token' '0:' \
    "$(env -u OSC7577_TOKEN sh "$script" </dev/null; printf '%s:' "$?")"

[ "$failures" -eq 0 ] || exit 1
