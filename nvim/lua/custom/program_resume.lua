--- Program Resume for Neovim.
---
--- Keeps a Resume Session for this Neovim and reports `nvim -S <Resume Session>`
--- to the terminal through the Program Resume Protocol (OSC 7577), so the
--- terminal can restart Neovim with its tabs, windows, and files after the
--- terminal itself restarts. rex/init.lua trusts only Resume Sessions in
--- this module's directory.
--- https://www.superlogical.com/rex/docs/build/program-resume
local M = {}

--- Resume Sessions last saved longer ago than this are removed. Neovim saves
--- a loaded Resume Session right away, so the age also counts from loading.
--- https://www.superlogical.com/rex/docs/build/program-resume#state-files
local max_age_seconds = 30 * 24 * 60 * 60

--- How long to wait after the last change before saving.
local save_delay_ms = 1000

--- 'sessionoptions' for a Resume Session. Leaving out `blank`, `help`, and
--- `terminal` skips windows that a session cannot bring back as they were:
--- terminal Tool Tabs, file-tree windows, and help windows.
local session_options = 'buffers,curdir,folds,tabpages,winsize'

--- Events after which the Resume Session may be out of date.
local change_events = {
  'BufAdd',
  'BufDelete',
  'BufEnter',
  'CursorHold',
  'DirChanged',
  'FocusLost',
  'TabClosed',
  'TabNew',
  'VimResized',
  'WinClosed',
  'WinNew',
  'WinResized',
}

---@alias program_resume.Token string 22 to 64 characters from `[A-Za-z0-9_-]`.

---@class program_resume.SessionFile
---@field path string
---@field mtime integer Seconds since the Unix epoch.

---@class program_resume.Resume
---@field token program_resume.Token
---@field owner integer Process ID of the TUI, the process the terminal starts again.
---@field session string Absolute path of this Neovim's Resume Session.

--- What `M.track` needs from the outside world.
---@class program_resume.Adapters
---@field now fun(): integer Seconds since the Unix epoch.
---@field send fun(sequence: string) Writes to the terminal that runs this Neovim.
---@field save fun(path: string): true?, string? Writes the Resume Session, or returns nil and a message.
---@field remove fun(path: string) Removes the Resume Session if it exists.
---@field warn fun(message: string)

--- Called by the autocommands that `M.setup` creates.
---@class program_resume.Handlers
---@field save fun() Saves the Resume Session and reports it the first time.
---@field resumed fun() Reports again after Neovim gets the terminal back from a suspend.
---@field exit_requested fun() The user asked to quit; the exit may still be cancelled.
---@field exit_cancelled fun() The requested exit did not happen.
---@field leaving fun(dying: boolean) Neovim is exiting, `dying` after a deadly signal.

---@alias program_resume.Phase
---| 'unreported' # No report sent yet.
---| 'reported' # The terminal holds a record for the Resume Session.
---| 'stopped' # Neovim is exiting, or saving failed.

--- Parse the terminal's token.
---@param value string?
---@return program_resume.Token?
function M.parse_token(value)
  if value == nil or #value < 22 or #value > 64 or value:find '[^%w_-]' then return nil end
  return value
end

--- Sign a report body and wrap it in the OSC 7577 sequence. The mac is the
--- SHA-256 of the body, a colon, and the token; the token itself is never sent.
---@param token program_resume.Token
---@param body string
---@return string
local function sequence(token, body) return ('\27]7577;%s:mac=%s\27\\'):format(body, vim.fn.sha256(body .. ':' .. token)) end

--- Build the report that asks the terminal to resume a command.
---@param token program_resume.Token
---@param owner integer Process ID the record belongs to.
---@param time integer Seconds since the Unix epoch.
---@param argv string[] The resume command. The first element is the program.
---@return string sequence The complete OSC 7577 sequence.
function M.report(token, owner, time, argv)
  local encoded = vim.tbl_map(vim.base64.encode, argv)
  return sequence(token, ('pid=%d:time=%d:argv=%s'):format(owner, time, table.concat(encoded, ',')))
end

--- Build the report that removes the owner's record.
---@param token program_resume.Token
---@param owner integer
---@param time integer Seconds since the Unix epoch.
---@return string sequence
function M.clear(token, owner, time) return sequence(token, ('pid=%d:time=%d:clear=1'):format(owner, time)) end

--- Choose the Resume Sessions that are too old to keep.
---@param files program_resume.SessionFile[]
---@param now integer Seconds since the Unix epoch.
---@return string[] paths
function M.stale(files, now)
  return vim
    .iter(files)
    :filter(function(file) return now - file.mtime > max_age_seconds end)
    :map(function(file) return file.path end)
    :totable()
end

--- Track one Neovim's Resume Session and decide what to tell the terminal.
---
--- The record is cleared only when the user quits. When the terminal ends,
--- Neovim exits too, and that is exactly when the terminal needs the record.
---@param resume program_resume.Resume
---@param adapters program_resume.Adapters
---@return program_resume.Handlers
function M.track(resume, adapters)
  ---@type program_resume.Phase
  local phase = 'unreported'
  local exiting = false

  local function report() adapters.send(M.report(resume.token, resume.owner, adapters.now(), { 'nvim', '-S', resume.session })) end

  local function forget()
    if phase == 'reported' then adapters.send(M.clear(resume.token, resume.owner, adapters.now())) end
    adapters.remove(resume.session)
  end

  ---@type program_resume.Handlers
  return {
    save = function()
      if phase == 'stopped' then return end
      local saved, message = adapters.save(resume.session)
      if not saved then
        forget()
        phase = 'stopped'
        adapters.warn('Program Resume stopped: ' .. (message or 'the Resume Session could not be saved'))
      elseif phase == 'unreported' then
        report()
        phase = 'reported'
      end
    end,
    resumed = function()
      if phase == 'reported' then report() end
    end,
    exit_requested = function() exiting = true end,
    exit_cancelled = function() exiting = false end,
    leaving = function(dying)
      if phase == 'stopped' then return end
      if exiting and not dying then
        forget()
      else
        adapters.save(resume.session)
      end
      phase = 'stopped'
    end,
  }
end

--- Write a Resume Session with this module's 'sessionoptions'. Leaves the
--- user's 'sessionoptions' and |v:this_session| as they were.
---@param path string
---@return true? saved
---@return string? message
function M.write_session(path)
  local options, this_session = vim.o.sessionoptions, vim.v.this_session
  vim.o.sessionoptions = session_options
  local ok, err = pcall(vim.cmd.mksession, { args = { path }, bang = true })
  vim.o.sessionoptions = options
  vim.v.this_session = this_session
  if not ok then return nil, tostring(err) end
  return true
end

---@param tab integer
---@return boolean
local function is_empty_tab(tab)
  local windows = vim.api.nvim_tabpage_list_wins(tab)
  if #windows ~= 1 then return false end
  local buffer = vim.api.nvim_win_get_buf(windows[1])
  return vim.api.nvim_buf_get_name(buffer) == ''
    and vim.bo[buffer].buftype == ''
    and not vim.bo[buffer].modified
    and vim.api.nvim_buf_line_count(buffer) == 1
    and vim.api.nvim_buf_get_lines(buffer, 0, 1, true)[1] == ''
end

--- Close the tabs that a Resume Session brought back empty. A Tool Tab holds
--- only a terminal, which a Resume Session skips, so it returns as an empty
--- tab. The last tab always stays open.
function M.close_empty_tabs()
  for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
    if #vim.api.nvim_list_tabpages() > 1 and is_empty_tab(tab) then vim.cmd.tabclose(vim.api.nvim_tabpage_get_number(tab)) end
  end
end

--- Return the directory that holds Resume Sessions, spelled through `$HOME`.
---
--- Neovim resolves a symbolic link in `$HOME` before it builds |stdpath()|,
--- while a trust rule such as `~/.local/state/nvim/resume` in rex/init.lua
--- matches the reported path as text, with `~` as the user's `$HOME`.
---@return string
function M.session_directory()
  local directory = vim.fs.joinpath(vim.fn.stdpath 'state' --[[@as string]], 'resume')
  local home = vim.env.HOME
  local real_home = home and vim.uv.fs_realpath(home)
  if home and real_home and real_home ~= home and vim.startswith(directory, real_home .. '/') then
    return home .. directory:sub(#real_home + 1)
  end
  return directory
end

--- Find the TUI behind a UI channel. Other UIs, such as a GUI that embeds
--- Neovim, have no terminal to report to.
---@param channel integer
---@return integer? pid
local function tui_pid(channel)
  local client = vim.api.nvim_get_chan_info(channel).client
  if type(client) ~= 'table' or client.name ~= 'nvim-tui' or type(client.attributes) ~= 'table' then return nil end
  local writes_to_tty = vim.iter(vim.api.nvim_list_uis()):any(function(ui) return ui.chan == channel and ui.stdout_tty == true end)
  if not writes_to_tty then return nil end
  return tonumber(client.attributes.pid)
end

--- Return the Resume Session this Neovim was started with, through `nvim -S`.
---@param directory string
---@return string?
local function loaded_session(directory)
  local path = vim.v.this_session
  if path == '' or not vim.uv.fs_stat(path) then return nil end
  -- Neovim may spell the loaded path through the real home directory.
  if vim.uv.fs_realpath(vim.fs.dirname(path)) ~= vim.uv.fs_realpath(directory) then return nil end
  return vim.fs.joinpath(directory, vim.fs.basename(path))
end

---@param directory string
---@return string
local function new_session(directory)
  local bytes = assert(vim.uv.random(16))
  local name = bytes:gsub('.', function(byte) return ('%02x'):format(byte:byte()) end)
  return vim.fs.joinpath(directory, name .. '.vim')
end

---@param path string
local function remove(path) vim.uv.fs_unlink(path) end

---@param directory string
---@param keep string
local function remove_stale_sessions(directory, keep)
  ---@type program_resume.SessionFile[]
  local files = {}
  for name, kind in vim.fs.dir(directory) do
    local path = vim.fs.joinpath(directory, name)
    local stat = vim.uv.fs_stat(path)
    if kind == 'file' and path ~= keep and stat then files[#files + 1] = { path = path, mtime = stat.mtime.sec } end
  end
  vim.iter(M.stale(files, os.time())):each(remove)
end

--- Start tracking once the TUI is known.
---@param token program_resume.Token
---@param owner integer
---@param group integer
local function start(token, owner, group)
  local directory = M.session_directory()
  vim.fn.mkdir(directory, 'p')
  -- A Resume Session is as sensitive as a shell startup file.
  vim.uv.fs_chmod(directory, tonumber('700', 8))
  local session = loaded_session(directory) or new_session(directory)
  remove_stale_sessions(directory, session)

  local handlers = M.track({ token = token, owner = owner, session = session }, {
    now = os.time,
    send = vim.api.nvim_ui_send,
    save = M.write_session,
    remove = remove,
    warn = function(message) vim.notify(message, vim.log.levels.WARN) end,
  })

  local timer = assert(vim.uv.new_timer())
  vim.api.nvim_create_autocmd(change_events, {
    group = group,
    desc = 'Save the Resume Session after a change',
    callback = function()
      -- Windows can still close after VimLeavePre has closed the timer.
      if not timer:is_closing() then timer:start(save_delay_ms, 0, vim.schedule_wrap(handlers.save)) end
    end,
  })
  vim.api.nvim_create_autocmd('VimResume', { group = group, desc = 'Report the Resume Session again', callback = handlers.resumed })
  vim.api.nvim_create_autocmd('ExitPre', {
    group = group,
    desc = 'Note that the user asked to quit',
    callback = function()
      handlers.exit_requested()
      -- An exit that goes ahead reaches VimLeavePre before the event loop
      -- runs again. If this runs, a modified buffer cancelled the exit.
      vim.schedule(handlers.exit_cancelled)
    end,
  })
  vim.api.nvim_create_autocmd('VimLeavePre', {
    group = group,
    desc = 'Clear or keep the Resume Session',
    callback = function()
      timer:stop()
      timer:close()
      handlers.leaving(vim.v.dying > 0)
    end,
  })
  handlers.save()
end

--- Take the terminal's token and report this Neovim once its TUI attaches.
---
--- Call early in init.lua. The token is removed from Neovim's environment
--- before anything starts a child process, so terminals, lazygit, and Hunk
--- cannot report in Neovim's place.
function M.setup()
  local token = M.parse_token(vim.env.OSC7577_TOKEN)
  vim.env.OSC7577_TOKEN = nil
  if not token then return end

  local group = vim.api.nvim_create_augroup('program-resume', { clear = true })
  vim.api.nvim_create_autocmd('SessionLoadPost', {
    group = group,
    desc = 'Close the tabs a Resume Session brought back empty',
    callback = function()
      if loaded_session(M.session_directory()) then M.close_empty_tabs() end
    end,
  })
  local started = false
  vim.api.nvim_create_autocmd('UIEnter', {
    group = group,
    desc = 'Start Program Resume for the TUI',
    callback = function()
      local owner = not started and tui_pid(vim.v.event.chan)
      if not owner then return end
      started = true
      start(token, owner, group)
    end,
  })
end

return M
