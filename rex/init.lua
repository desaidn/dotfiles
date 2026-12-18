-- Rex trust rules for Program Resume. Rex restarts a program after a server
-- restart only when a rule here, or one Rex ships, trusts its command.
-- https://www.superlogical.com/rex/docs/customize/resume-rules
--
-- Rex's built-in claude rule trusts the reports from rex/agent-resume.sh, so
-- it needs no change here. Nothing reports Codex; see rex/README.md.

-- Neovim reports `nvim -S <Resume Session>` from
-- nvim/lua/custom/program_resume.lua. `-S` runs the file as a script, so trust
-- only files in the directory that module writes.
rex.set('resume.trust.nvim', {
  command = { 'nvim', '-S', rex.match.under '~/.local/state/nvim/resume' },
})

-- lazygit and btop don't report. Rex finds them in the foreground and starts
-- them again in the same directory when they were started without arguments.
rex.set('resume.trust.lazygit', { command = { 'lazygit' }, detect = true })
rex.set('resume.trust.btop', { command = { 'btop' }, detect = true })
