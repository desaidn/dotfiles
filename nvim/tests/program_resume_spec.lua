-- Check custom.program_resume: report signing against the published examples
-- in the Program Resume Protocol, the Resume Session lifecycle, token removal,
-- and a Resume Session round trip.
-- https://www.superlogical.com/rex/docs/build/program-resume#examples
local failures = {}
local script = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p')
local nvim_root = vim.fs.normalize(vim.fs.dirname(script) .. '/..')
package.path = nvim_root .. '/lua/?.lua;' .. package.path

local resume = require 'custom.program_resume'

local function check(name, body)
  local ok, err = pcall(body)
  if ok then
    io.stdout:write('PASS ', name, '\n')
    return
  end
  failures[#failures + 1] = name
  io.stderr:write('FAIL ', name, '\n  ', tostring(err):gsub('\n', '\n  '), '\n')
end

local function equal(expected, actual)
  assert(vim.deep_equal(expected, actual), ('expected %s, got %s'):format(vim.inspect(expected), vim.inspect(actual)))
end

local token = 'dummy-token-replace-me'

check('signs the protocol example for a Neovim session', function()
  equal(
    '\27]7577;pid=74877:time=1795543200:argv=bnZpbQ==,LVM=,L2hvbWUvdXNlci8ubG9jYWwvc3RhdGUvbnZpbS9zZXNzaW9ucy84ZjJjMWQudmlt'
      .. ':mac=9dbb99bfb856749a87563839d7ce9062818d78cf25909db93f309e0cd3b1909b\27\\',
    resume.report(token, 74877, 1795543200, { 'nvim', '-S', '/home/user/.local/state/nvim/sessions/8f2c1d.vim' })
  )
end)

check('signs the protocol example for clearing a record', function()
  equal(
    '\27]7577;pid=74877:time=1795543200:clear=1:mac=c30603369f98fef581a4098be889175b0c74f0641e49f8b25f4326cb38f97c93\27\\',
    resume.clear(token, 74877, 1795543200)
  )
end)

check('accepts only tokens the protocol allows', function()
  equal(token, resume.parse_token(token))
  equal(('a'):rep(64), resume.parse_token(('a'):rep(64)))
  equal(nil, resume.parse_token(nil))
  equal(nil, resume.parse_token(('a'):rep(21)))
  equal(nil, resume.parse_token(('a'):rep(65)))
  equal(nil, resume.parse_token(('a'):rep(21) .. ':'))
end)

check('removes only Resume Sessions older than 30 days', function()
  local day = 24 * 60 * 60
  local now = 100 * day
  equal(
    { '/old.vim' },
    resume.stale({
      { path = '/old.vim', mtime = now - 31 * day },
      { path = '/edge.vim', mtime = now - 30 * day },
      { path = '/new.vim', mtime = now - day },
    }, now)
  )
end)

-- A fake outside world that records what the tracker asks of it.
local function fake_adapters(save_result)
  local events = {}
  local adapters = {
    now = function() return 1795543200 end,
    send = function(sequence) events[#events + 1] = sequence:match '7577;pid=%d+:time=%d+:(%a+)' end,
    save = function()
      events[#events + 1] = 'save'
      if save_result then return true end
      return nil, 'disk full'
    end,
    remove = function() events[#events + 1] = 'remove' end,
    warn = function(message) events[#events + 1] = message end,
  }
  return adapters, events
end

local resume_case = { token = token, owner = 4242, session = '/state/nvim/resume/a.vim' }

check('reports the Resume Session once after the first save', function()
  local adapters, events = fake_adapters(true)
  local handlers = resume.track(resume_case, adapters)
  handlers.save()
  handlers.save()
  equal({ 'save', 'argv', 'save' }, events)
end)

check('reports again after Neovim resumes from a suspend', function()
  local adapters, events = fake_adapters(true)
  local handlers = resume.track(resume_case, adapters)
  handlers.resumed()
  handlers.save()
  handlers.resumed()
  equal({ 'save', 'argv', 'argv' }, events)
end)

check('clears the record and removes the Resume Session when the user quits', function()
  local adapters, events = fake_adapters(true)
  local handlers = resume.track(resume_case, adapters)
  handlers.save()
  handlers.exit_requested()
  handlers.leaving(false)
  handlers.save()
  equal({ 'save', 'argv', 'clear', 'remove' }, events)
end)

check('keeps the record when the terminal ends Neovim', function()
  local adapters, events = fake_adapters(true)
  local handlers = resume.track(resume_case, adapters)
  handlers.save()
  handlers.leaving(false)
  equal({ 'save', 'argv', 'save' }, events)
end)

check('keeps the record after a deadly signal, even during a quit', function()
  local adapters, events = fake_adapters(true)
  local handlers = resume.track(resume_case, adapters)
  handlers.save()
  handlers.exit_requested()
  handlers.leaving(true)
  equal({ 'save', 'argv', 'save' }, events)
end)

check('keeps the record when a quit is cancelled', function()
  local adapters, events = fake_adapters(true)
  local handlers = resume.track(resume_case, adapters)
  handlers.save()
  handlers.exit_requested()
  handlers.exit_cancelled()
  handlers.leaving(false)
  equal({ 'save', 'argv', 'save' }, events)
end)

check('stops with one warning when saving fails', function()
  local adapters, events = fake_adapters(false)
  local handlers = resume.track(resume_case, adapters)
  handlers.save()
  handlers.save()
  handlers.resumed()
  handlers.leaving(false)
  equal({ 'save', 'remove', 'Program Resume stopped: disk full' }, events)
end)

check('clears a reported record when a later save fails', function()
  local adapters, events = fake_adapters(true)
  local handlers = resume.track(resume_case, adapters)
  handlers.save()
  adapters.save = function()
    events[#events + 1] = 'save'
    return nil, 'disk full'
  end
  handlers.save()
  equal({ 'save', 'argv', 'save', 'clear', 'remove', 'Program Resume stopped: disk full' }, events)
end)

check('removes the token before Neovim starts child processes', function()
  vim.env.OSC7577_TOKEN = token
  resume.setup()
  equal(nil, vim.env.OSC7577_TOKEN)
  local child = vim.system({ 'sh', '-c', 'printf %s "${OSC7577_TOKEN-unset}"' }, { text = true }):wait()
  equal('unset', child.stdout)
  vim.api.nvim_del_augroup_by_name 'program-resume'
end)

check('spells the Resume Session directory through a symlinked home', function()
  local real_home = vim.fn.tempname()
  vim.fn.mkdir(real_home, 'p')
  real_home = assert(vim.uv.fs_realpath(real_home))
  local linked_home = real_home .. '-link'
  assert(vim.uv.fs_symlink(real_home, linked_home))
  local probe = ("package.path = %q .. '/lua/?.lua;' .. package.path; io.stdout:write(require('custom.program_resume').session_directory())"):format(nvim_root)
  local env = { HOME = linked_home, PATH = vim.env.PATH }
  local result = vim.system({ vim.v.progpath, '--clean', '--headless', '-c', 'lua ' .. probe, '-c', 'qa!' }, { env = env, clear_env = true, text = true }):wait()
  vim.fn.delete(linked_home)
  vim.fn.delete(real_home, 'rf')
  equal(0, result.code)
  equal(linked_home .. '/.local/state/nvim/resume', result.stdout)
end)

check('saves files and windows but not terminals, and closes the empty tabs left behind', function()
  local directory = vim.fn.tempname()
  vim.fn.mkdir(directory, 'p')
  local session = directory .. '/session.vim'
  for _, name in ipairs { 'a.txt', 'b.txt' } do
    vim.fn.writefile({ name }, directory .. '/' .. name)
  end
  vim.cmd.cd(directory)
  vim.cmd.edit 'a.txt'
  vim.cmd.vsplit()
  vim.cmd.enew()
  vim.bo.buftype = 'nofile'
  vim.cmd.file 'neo-tree filesystem [1]'
  vim.cmd 'tabnew b.txt'
  vim.cmd.tabnew()
  vim.cmd.terminal()
  local options = vim.o.sessionoptions
  vim.v.this_session = '/elsewhere/Session.vim'

  equal(true, resume.write_session(session))
  equal(options, vim.o.sessionoptions)
  equal('/elsewhere/Session.vim', vim.v.this_session)

  local probe = ([[
    package.path = %q .. '/lua/?.lua;' .. package.path
    require('custom.program_resume').close_empty_tabs()
    local tabs = {}
    for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
      local windows = {}
      for _, window in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
        windows[#windows + 1] = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(window)), ':t')
      end
      tabs[#tabs + 1] = windows
    end
    io.stdout:write(vim.json.encode(tabs))
  ]]):format(nvim_root)
  local loaded = vim.system({ vim.v.progpath, '--clean', '--headless', '-S', session, '-c', 'lua ' .. probe, '-c', 'qa!' }, { text = true }):wait()
  equal(0, loaded.code)
  equal({ { 'a.txt' }, { 'b.txt' } }, vim.json.decode(loaded.stdout))
  vim.cmd 'silent! %bwipeout!'
  vim.fn.delete(directory, 'rf')
end)

if #failures > 0 then
  io.stderr:write(('%d failed\n'):format(#failures))
  os.exit(1)
end
