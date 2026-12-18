# Run the program that Rex resumes, the way Rex's own fish startup does. The
# zsh handoff in zsh/.zshrc passes it here through --init-command.
#
# fish runs --init-command before it turns on job control, so the program
# would otherwise share fish's process group. Rex would then not see it in
# the foreground, which is how it finds lazygit and btop, and Ctrl-Z would
# not stop it. Emitting fish_prompt first lets prompt hooks, such as mise's,
# set up the directory's environment, and the exec events let history tools
# record the command.
#
# Arguments: the program and its arguments.
# Returns: the program's exit status.
function __dotfiles_resume_program --description 'Run the program that Rex resumes'
    set -l mode interactive
    status is-full-job-control; and set mode full
    status is-no-job-control; and set mode none
    set -l line (string escape -- $argv | string join ' ')
    emit fish_prompt
    emit fish_preexec $line
    status job-control full
    command $argv
    set -l result $status
    status job-control $mode
    emit fish_postexec $line
    return $result
end
