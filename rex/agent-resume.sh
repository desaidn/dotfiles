#!/bin/sh
# Report a Claude Code session to the terminal through the Program Resume
# Protocol (OSC 7577), so the terminal can restart the session after the
# terminal restarts.
# https://www.superlogical.com/rex/docs/build/program-resume
#
# Usage: agent-resume.sh <HOOK_INPUT
#
# Runs as Claude Code's SessionStart and Stop hooks. Claude Code writes the
# hook input as JSON on standard input: "session_id" names the session, and
# "transcript_path" names the file that `claude --resume` reads. Claude Code
# writes that file only after the first reply, so a new or cleared session
# has none at SessionStart. Then the script clears the record, because
# resuming the session would only print "No conversation found". The Stop
# hook reports the session once the file exists.
#
# Codex cannot use this hook: it removes OSC7577_TOKEN from its environment at
# startup, so its hooks never see the token.
#
# The record's owner is the nearest process above the hook that runs directly
# under a shell. Rex refuses a record whose process runs under a program other
# than a shell, and it prefers a record from an ancestor. A `claude` command
# can be a launcher that starts Claude Code as a child, so the launcher must
# own the record. Claude Code started by another agent's tool, such as
# `claude -p` from the Bash tool, finds itself under the tool's shell instead,
# with no terminal, so it reports nothing and leaves the pane's record alone.
# Finding the owner by its place in the process tree, not by name, also covers
# Claude Code's native install, whose program file is named after its version.
#
# Globals:
#   OSC7577_TOKEN  The terminal's token. Without it the script does nothing.
# Outputs:
#   Writes the report to the owner's terminal device. Writes nothing to
#   standard output or standard error, which the agent may read as context.
# Returns:
#   Always 0, so a failure never blocks the agent.

# Print the arguments as standard base64 elements joined by commas, the form
# of the report's argv key.
# Arguments:
#   Each element of the resume command.
encode_argv() {
    separator=
    for argument do
        printf '%s%s' "$separator" "$(printf '%s' "$argument" | base64 | tr -d '\n')"
        separator=,
    done
}

# Print a complete OSC 7577 sequence: the body, then its mac, the SHA-256 of
# the body, a colon, and the token. printf is a builtin here, so the token
# never appears in the process list.
# Globals:
#   OSC7577_TOKEN
# Arguments:
#   The report body without its mac key.
sequence() {
    mac=$(printf '%s:%s' "$1" "$OSC7577_TOKEN" | {
        if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi
    } | cut -c1-64)
    # The format ends with ESC and a backslash, the String Terminator.
    # shellcheck disable=SC1003
    printf '\033]7577;%s:mac=%s\033\\' "$1" "$mac"
}

# Print the report of a resume command.
# Arguments:
#   The owning process ID, the time in seconds since the Unix epoch, then
#   each element of the resume command.
report() {
    owner=$1 time=$2
    shift 2
    sequence "pid=$owner:time=$time:argv=$(encode_argv "$@")"
}

# Print the report that removes the owner's record.
# Arguments:
#   The owning process ID and the time in seconds since the Unix epoch.
clear_record() {
    sequence "pid=$1:time=$2:clear=1"
}

# Print the first string value named KEY in JSON on standard input. A value
# with an escaped quote ends early, which leaves a session ID that fails its
# check or a transcript path that names no file.
# Arguments:
#   The key.
# Returns:
#   1 when no string value has that key.
json_string() {
    tr -d '\n' | awk -v key="$1" '
        match($0, "\"" key "\"[ \t\r]*:[ \t\r]*\"[^\"]*\"") {
            value = substr($0, RSTART, RLENGTH)
            sub(/^[^:]*:[ \t\r]*"/, "", value)
            print substr(value, 1, length(value) - 1)
            found = 1
        }
        END { exit !found }'
}

# Print the session ID from hook input JSON on standard input. Accepts only a
# lowercase UUID, the form Claude Code uses.
# Returns:
#   1 when the input has no session ID in that form.
session_id() {
    id=$(json_string session_id) || return 1
    printf '%s\n' "$id" |
        grep -Eqx '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' ||
        return 1
    printf '%s\n' "$id"
}

# Print every process as a line of its ID, parent ID, terminal, and program.
# Linux prints the program as a name, macOS as a path that can hold spaces.
process_table() {
    ps -A -o pid= -o ppid= -o tty= -o comm=
}

# Print the owner of the agent's record and its terminal, separated by a
# space. Reads the process table from standard input and walks up from PID to
# the first process that is not a shell and whose parent is a shell. A
# process with no terminal shows ? on Linux and ?? on macOS. A login shell's
# program starts with a dash.
# Arguments:
#   The process ID to start from.
# Returns:
#   1 when no such process exists or it has no terminal.
find_owner() {
    awk -v start="$1" '
        function shell(name) {
            return name ~ /^(sh|bash|dash|zsh|fish|ksh|mksh|yash|tcsh|csh|nu)$/
        }
        {
            program = $4
            for (i = 5; i <= NF; i++) program = program " " $i
            sub(/.*\//, "", program)
            sub(/^-/, "", program)
            parent[$1] = $2
            terminal[$1] = ($3 == "?" || $3 == "??") ? "" : $3
            name[$1] = program
        }
        END {
            pid = start
            while (pid in parent) {
                up = parent[pid]
                if (!shell(name[pid]) && (up in name) && shell(name[up])) {
                    if (terminal[pid] == "") exit 1
                    print pid, terminal[pid]
                    exit 0
                }
                pid = up
            }
            exit 1
        }'
}

# Print the device of a terminal. Hooks run without a controlling terminal,
# so /dev/tty is not available to them.
# Arguments:
#   The terminal as ps names it, such as pts/3 or ttys003.
# Returns:
#   1 when the device is not a writable character device.
terminal_device() {
    device=/dev/$1
    [ -c "$device" ] && [ -w "$device" ] || return 1
    printf '%s\n' "$device"
}

main() {
    [ -n "${OSC7577_TOKEN-}" ] || return 0
    input=$(cat)
    session=$(printf '%s' "$input" | session_id) || return 0
    transcript=$(printf '%s' "$input" | json_string transcript_path) || transcript=
    found=$(process_table | find_owner "$$") || return 0
    owner=${found% *}
    device=$(terminal_device "${found#* }") || return 0
    now=$(date +%s)
    if [ -n "$transcript" ] && [ -f "$transcript" ]; then
        report "$owner" "$now" claude --resume "$session"
    else
        clear_record "$owner" "$now"
    fi >"$device"
}

# Run only when started as this file, so tests/agent_resume_test.sh can
# source the functions above.
case ${0##*/} in
    agent-resume.sh)
        main "$@" 2>/dev/null
        exit 0
        ;;
esac
