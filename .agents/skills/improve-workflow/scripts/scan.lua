-- Scan local Claude Code and Codex transcripts for workflow friction.
--
--   TZ=America/New_York nvim -l scan.lua --since 2026-12-08T16:00 [options]
--
-- Options:
--   --since UTC      first timestamp to include, ISO 8601 (required)
--   --until UTC      end of the range, not included
--   --exclude ID     skip sessions whose file name contains ID (repeatable)
--   --session ID     print only sessions whose file name contains ID; the
--                    totals then cover only those sessions
--   --messages       list every measure hit instead of the first 5, and
--                    every typed user message with its measure tags
--   --context        like --messages, and also print the agent's last
--                    reply before each typed message
--   --tagged         like --messages, but list only typed messages with a
--                    measure tag, with the agent's reply before and after
--   --grep REGEX     list tool calls, by tool name and input, and tool
--                    results that match a Vim regex
--   --repeats        list only requests the user made in more than one
--                    session or on more than one day, grouped by wording
--
-- A typed message is one the user wrote: a prompt, a prompt queued while the
-- agent was busy, text typed after a slash command that runs a skill, or an
-- answer to the agent's question tool. A message sent
-- again within two minutes with nearly the same text, such as a typo fix or
-- a message sent before it was finished, counts once. The comments the user
-- writes in a Hunk review get the same measures, with totals of their own.
--
-- The calling session is skipped automatically when the harness sets
-- CLAUDE_CODE_SESSION_ID or CODEX_THREAD_ID. Times print in the zone set by
-- TZ. The measures below are a first pass: read every hit before counting it
-- as friction.

local M = {
  -- Typed user messages, ignoring lines that quote the agent with '>'.
  wording = [[what (the fuck )?does (this|that|it) (really |even )?mean|what is this|what (do|so) you mean|makes no sense|doesn't make sense|unclear|not (super |very )?clear|(to )@<!be clear|plainly|jargon|wtf is|say the full|terse|trying to say|no idea what|explain (\w+ ){0,3}simply|simple terms|verbose|from what\?|w(ei|ie)rd (\w+ )?(line|sentence|phrase|wording|word)|this is w(ei|ie)rd|reads (random|w(ei|ie)rd|odd)|phrasing|settles what|what [0-9]+ (is|are) (this|these|you)|(what|which|who) .{0,40}referring to|not following|hard to follow|confusing|vague|is ambiguous|ambiguous here|elaborate|without (really )?explaining|without context]],
  fact = [[not true|don't invent|that's wrong|is wrong|incorrect|undersell]],
  discuss_first = [[discuss (before|first)|discuss for|propose (what|the change)|hold +up|before you (start|make)]],
  scope = [[(just|only) wanted|why .{0,20}did you .{0,30}(change|remove|move|add|rewrite)|why (are|were) you (changing|rewriting)|didn't ask|did not ask|never asked|don't .*rewrite|whack-a-mole|change only]],
  wrong_place = [[^where( is it)?\?$|should be in this (session|tab|window)|in the wrong (tab|session|window|pane)|wrong (tab|session|window|pane)]],
  review_reopen = [[review tabs? .{0,20}again|reopen.{0,30}review]],
  review_complaint = [[not opening the review|stop opening review|(only|just) (what|waht) you change|(what|waht) you changed? (in )?this (iteration|round)|without the mainline]],
  over_gating = [[stop (\w+ )?asking|don't (need to |have to )?ask|already (told|said|approved|asked)|bother me with|permissions? requests?|every little thing|do it now]],
  frustration = [[fuck|wtf|shit|cunt|\?\?\?]],
}
local USER_MEASURES = { 'wording', 'fact', 'discuss_first', 'scope', 'review_reopen', 'review_complaint', 'over_gating', 'wrong_place', 'frustration' }
-- Tool results, shell commands, and agent text.
local RESULT = { shell = [[zsh: |no matches found|parse error near|bad substitution|command not found]], editor = [[gnu nano|<nano>]] }
local COMMAND = { fixed_sleep = [[(^|[;&|] *)sleep [0-9]{2,}]] }
local ASSISTANT = { rex_miss = [[not (running )?(in|inside) (a )?rex|rex_session (is )?(not set|unset|empty)]] }
-- A review launch opens a terminal tab that runs Hunk.
local LAUNCHER = [[<rex>.*<window new>|<tab\.new>|<tab create>|<hc run>|<tmux new-window>|<rex>.*<send>|<send-keys>|<pane run>|<hc send>]]
local HUNK = [[HunkReview|<hunk diff>]]
-- Commands that print a file, so a SKILL.md they name was read.
local READERS = { cat = true, sed = true, head = true, tail = true, less = true, bat = true, nl = true, awk = true }
-- Commands that type into another terminal or start another agent. Text they
-- carry that later shows up as a typed message was sent by an agent.
local SENDERS = { rex = true, tmux = true, herdr = true, ['herdr-app'] = true, hc = true, claude = true, codex = true }
local SKIP_PREFIX =
  { '[Request interrupted', 'Caveat:', 'Another Claude session', 'Base directory for this skill', 'This session is being continued', '# AGENTS.md' }
-- Claude Code's own commands. Text after one of them is a setting or a
-- compaction note, not a message to the agent, and it loads no skill.
local BUILTIN = {}
for name in
  ([[add-dir agents bug clear compact config context cost doctor effort exit export fast help hooks ide init login logout mcp memory model
  output-style permissions plugin release-notes remote-control rename resume rewind status statusline terminal-setup todos usage vim]]):gmatch '%S+'
do
  BUILTIN[name] = true
end
local EXAMPLES = 5

local function out(s) io.stdout:write(s, '\n') end
-- A list after a prefix, wrapped so that lines stay near 200 characters.
local function out_list(prefix, items)
  local line = prefix
  for i, item in ipairs(items) do
    local piece = item .. (i < #items and ',' or '')
    if line ~= prefix and #line + #piece > 200 then
      out(line)
      line = '       ' .. piece
    else
      line = line .. (line == prefix and '' or ' ') .. piece
    end
  end
  out(line)
end
-- Groups do not capture, because Vim allows only nine capturing groups.
local function re(p)
  local o, prev = {}, ''
  for c in p:gmatch '.' do
    table.insert(o, (c == '(' and prev ~= '\\' and prev ~= '%') and '%(' or c)
    prev = c
  end
  return vim.regex([[\c\v]] .. table.concat(o))
end
local function compile(t)
  local o = {}
  for k, v in pairs(t) do
    o[k] = re(v)
  end
  return o
end
local UM, RM, CM, AM = compile(M), compile(RESULT), compile(COMMAND), compile(ASSISTANT)
local LAUNCH, HUNK_RE = re(LAUNCHER), re(HUNK)
local function hit(r, s) return s ~= '' and r:match_str(s) ~= nil end

local opts = { exclude = {} }
local i = 1
while i <= #arg do
  local a = arg[i]
  if a == '--messages' or a == '--context' or a == '--tagged' then
    opts[a:sub(3)], opts.messages = true, true
  elseif a == '--repeats' then
    opts.repeats = true
  elseif a == '--exclude' then
    i = i + 1
    table.insert(opts.exclude, arg[i])
  elseif a == '--since' or a == '--until' or a == '--grep' or a == '--session' then
    i = i + 1
    opts[a:sub(3)] = arg[i]
  else
    io.stderr:write('unknown option ' .. a .. '\n')
    os.exit(2)
  end
  i = i + 1
end
if not opts.since then
  io.stderr:write '--since is required\n'
  os.exit(2)
end
for _, var in ipairs { 'CLAUDE_CODE_SESSION_ID', 'CODEX_THREAD_ID' } do
  local id = os.getenv(var)
  if id and id ~= '' then table.insert(opts.exclude, id) end
end
local GREP = opts.grep and re(opts.grep)

-- Seconds since the epoch for a UTC timestamp, without the local time zone.
local function epoch(ts)
  local y, mo, d, h, mi, sec = ts:match '^(%d+)-(%d+)-(%d+)T(%d+):(%d+):?(%d*)'
  if not y then return 0 end
  y, mo, d = tonumber(y), tonumber(mo), tonumber(d)
  if mo <= 2 then y = y - 1 end
  local era = math.floor(y / 400)
  local yoe = y - era * 400
  local doy = math.floor((153 * ((mo + 9) % 12) + 2) / 5) + d - 1
  local days = era * 146097 + yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy - 719468
  return days * 86400 + tonumber(h) * 3600 + tonumber(mi) * 60 + (tonumber(sec) or 0)
end
local function show(ts) return os.date('%m-%d %H:%M', epoch(ts)) end
---A session's short ID: the first part of the first UUID in its file name,
---which `--session` also accepts. Codex file names start with a date.
---@param id string
---@return string
local function short_id(id) return id:match '(%x%x%x%x%x%x%x%x)%-%x%x%x%x%-' or id:sub(1, 8) end
-- The range includes `--since` and stops just before `--until`, so two
-- ranges that share an end and a start count each entry once.
local function in_range(ts) return ts ~= '' and ts >= opts.since and (not opts['until'] or ts < opts['until']) end
local function squash(s) return vim.trim((s:gsub('%s+', ' '))) end
-- Letters and digits only, so shell quoting and escapes do not hide a match.
local function bare(s) return (s:lower():gsub('[^%w]', '')) end
local function oneline(s, n)
  s = squash(s)
  return #s > n and s:sub(1, n) .. '...' or s
end
local function str(v)
  if type(v) == 'string' then return v end
  return vim.json.encode(v)
end
local function decoded(v)
  if type(v) ~= 'string' then return v end
  local ok, d = pcall(vim.json.decode, v, { luanil = { object = true, array = true } })
  return ok and type(d) == 'table' and d or v
end
-- Fields that hold labels, encoded images, or signatures rather than text.
local BINARY = { type = true, data = true, image_url = true, source = true, signature = true }
-- Every string inside a decoded value, joined with newlines. A string that
-- holds JSON, as some tool outputs do, is decoded first.
local function plain(v)
  if type(v) == 'string' then
    if v:match '^%s*[{%[]' then
      local d = decoded(v)
      if type(d) == 'table' then return plain(d) end
    end
    return v
  end
  if type(v) ~= 'table' then return '' end
  local parts = {}
  for k, x in pairs(v) do
    if not BINARY[k] then table.insert(parts, plain(x)) end
  end
  return table.concat(parts, '\n')
end
-- The shell commands in a tool call: its command field, or the quoted strings
-- in a script tool's source, such as Codex's JavaScript runner.
local function commands_of(input)
  if type(input) == 'table' then
    local c = input.command or input.cmd
    if type(c) == 'table' then c = table.concat(c, ' ') end
    return type(c) == 'string' and c ~= '' and { c } or {}
  end
  if type(input) ~= 'string' then return {} end
  -- Hide escaped quotes while splitting, then put them back.
  local hidden = input:gsub('\\"', '\1'):gsub("\\'", '\2')
  local list = {}
  for _, q in ipairs { '"', "'", '`' } do
    for body in hidden:gmatch(q .. '(.-)' .. q) do
      if body ~= '' then table.insert(list, (body:gsub('\1', '"'):gsub('\2', "'"))) end
    end
  end
  return list
end
-- The verbs that start each command in a shell command line.
-- Words that run the command after them, as in `for ...; do cat "$f"`.
local PREFIXES = { ['do'] = true, ['then'] = true, ['else'] = true, xargs = true, sudo = true, time = true, command = true, exec = true }
local function verbs(cmd)
  local list = {}
  for seg in (cmd .. '\n'):gmatch '([^\n;&|]*)' do
    local rest = seg
    local verb = rest:match '^%s*([%w_./-]+)'
    while verb and PREFIXES[verb] do
      rest = rest:gsub('^%s*[%w_./-]+', '', 1)
      verb = rest:match '^%s*([%w_./-]+)'
    end
    if verb then table.insert(list, { verb = vim.fs.basename(verb), seg = rest }) end
  end
  return list
end
-- The value of a JavaScript string expression made of string literals,
-- constants the same script defines, and `load("name")`, which Codex's `exec`
-- tool uses to read a value an earlier call kept with `store`. Nil when any
-- part is something else.
local function js_value(expr, source, stored, depth)
  depth = depth or 0
  if depth > 5 then return nil end
  local parts, rest = {}, vim.trim(expr)
  while rest ~= '' do
    local q, lit, after = rest:sub(1, 1), nil, nil
    if q == '"' or q == "'" then
      lit, after = rest:match('^' .. q .. '([^' .. q .. '\\]*)' .. q .. '(.*)$')
    end
    if lit then
      table.insert(parts, lit)
    elseif q == '`' then
      lit, after = rest:match '^`([^`\\]*)`(.*)$'
      if not lit then return nil end
      local ok = true
      lit = lit:gsub('%${([%w_]+)}', function(v)
        local def = source:match('%f[%w_]' .. v .. '%s*=%s*([^;\n]+)')
        local val = def and js_value(def, source, stored, depth + 1)
        if not val then ok = false end
        return val or ''
      end)
      if not ok then return nil end
      table.insert(parts, lit)
    else
      local key
      key, after = rest:match '^load%(%s*["\']([%w_%-]+)["\']%s*%)(.*)$'
      if key then
        if not stored[key] then return nil end
        table.insert(parts, stored[key])
      else
        local v
        v, after = rest:match '^([%a_][%w_]*)(.*)$'
        local def = v and source:match('%f[%w_.]' .. v .. '%s*=%s*([^;\n]+)')
        local val = def and def ~= expr and js_value(def, source, stored, depth + 1)
        if not val then return nil end
        table.insert(parts, val)
      end
    end
    rest = vim.trim(after or '')
    if rest ~= '' then
      if rest:sub(1, 1) ~= '+' then return nil end
      rest = vim.trim(rest:sub(2))
    end
  end
  return #parts > 0 and table.concat(parts) or nil
end
-- Keep the values a Codex `exec` call stores, in the order it stores them.
local function remember_stores(source, stored)
  for args in source:gmatch 'store%s*(%b())' do
    local key, expr = args:match '^%(%s*["\']([%w_%-]+)["\']%s*,%s*(.-)%s*%)$'
    local val = key and js_value(expr, source, stored)
    if val then stored[key] = val end
  end
end
-- A file path from an edit, with shell or script variables that the same tool
-- call sets filled in, made absolute against the call's working directory.
-- A relative path is taken from the directory of the call's first `cd`.
local function fill(path, source, stored)
  return (
    path:gsub('%${?([%w_]+)}?', function(var)
      local def = source:match('%f[%w_]' .. var .. '%s*=%s*([^;\n]+)')
      return source:match('%f[%w_]' .. var .. '%s*=%s*["\'`]([^"\'`$]+)["\'`]')
        or source:match('%f[%w_]' .. var .. '=([%w_./~-]+)[%s;&|]')
        or source:match('%f[%w_]' .. var .. '=([%w_./~-]+)$')
        or stored and def and js_value(def, source, stored)
    end)
  )
end
-- The same folder can have two paths through a link, so resolve links.
local function absolute(path, base)
  if not vim.startswith(path, '/') and not vim.startswith(path, '$') and not vim.startswith(path, '~') and base then path = base .. '/' .. path end
  path = vim.fs.normalize(path)
  local real = vim.uv.fs_realpath(path)
  if real then return real end
  local dir = vim.uv.fs_realpath(vim.fs.dirname(path))
  return dir and vim.fs.joinpath(dir, vim.fs.basename(path)) or path
end
-- A command line with the variables the same tool call sets filled in, so a
-- Hunk command passed in a variable, as `development-review` does, is seen.
local function expand(line, source)
  return (
    line:gsub('%${?([%w_]+)}?', function(var)
      local at = '%f[%w_]' .. var
      return source:match(at .. '="([^"]*)"') or source:match(at .. "='([^']*)'") or source:match(at .. '=([^%s;&|"\']+)')
    end)
  )
end
local function first_cd(cmds)
  for _, cmd in ipairs(cmds or {}) do
    for _, v in ipairs(verbs(cmd)) do
      local dir = v.verb == 'cd' and v.seg:match '^%s*cd%s+["\']?([%w_./~${}-]+)["\']?%s*$'
      if dir then return dir end
    end
  end
end
---Where each `cd` in a command line starts, and the directory it names.
---@param text string
---@return { at: integer, dir: string }[]
local function cd_steps(text)
  local steps = {}
  for at, seg in (text .. '\n'):gmatch '()([^\n;&|]*)' do
    local dir = seg:match '^%s*cd%s+["\']?([%w_./~${}-]+)["\']?%s*$'
    if dir then table.insert(steps, { at = at, dir = dir }) end
  end
  return steps
end
---The directory the shell is in at a point in a command line, after the
---`cd` commands before that point. Whether a `cd` worked is not in the
---transcript, and its directory may have been removed since, so the caller
---chooses: with `keep_on_missing`, a `cd` to a directory that does not exist
---now leaves the shell where it was, as a failed `cd` does.
---@param text string the command or script text
---@param at integer the point in `text`
---@param source string the whole call, where its variables are set
---@param base string? the directory the call started in
---@param keep_on_missing boolean? treat a `cd` to a missing directory as failed
---@return string? dir the directory at `at`
---@return boolean found whether every `cd` target before `at` exists now
local function dir_at(text, at, source, base, keep_on_missing)
  local found = true
  for _, step in ipairs(cd_steps(text)) do
    if step.at > at then break end
    local dir = fill(step.dir, source)
    local target = absolute(dir, base)
    -- A directory named by a variable that the call does not set cannot be
    -- checked, so it is taken as written.
    local missing = not dir:find('$', 1, true) and not vim.uv.fs_stat(target)
    if missing then found = false end
    if not (missing and keep_on_missing) then base = target end
  end
  return base, found
end
---A path found in a command or script, made absolute against the directory
---the shell is in where the path appears. An absolute path stays as it is.
---@param path string the path as written, possibly with variables
---@param text string the command or script text the path was found in
---@param at integer where in `text` the path was found
---@param source string the whole call, where its variables are set
---@param base string? the call's working directory
---@param stored table<string, string>? values earlier Codex calls kept
---@param keep_on_missing boolean? see `dir_at`
---@return string
local function resolve(path, text, at, source, base, stored, keep_on_missing)
  return absolute(fill(path, source, stored), (dir_at(text, at, source, base, keep_on_missing)))
end
---The directories a tool call may have started in, most likely first. A
---Codex call names its own. In Claude Code, the directory the scan followed
---the shell to comes first, then the one the entry recorded, then the
---session's. Each can be wrong: the recorded one lags behind some `cd`
---commands, and following the shell misses a reset the result does not
---report.
---@param s table the session
---@param input any the call's decoded input
---@return string[]
local function call_bases(s, input)
  local bases, seen = {}, {}
  local workdir = type(input) == 'table' and type(input.workdir) == 'string' and input.workdir or nil
  for _, b in ipairs { workdir or false, s.shell_dir or false, s.entry_cwd or false, s.cwd or false } do
    if b and not seen[b] then
      seen[b] = true
      table.insert(bases, b)
    end
  end
  return bases
end
---Resolve a path against the first likely starting directory under which it
---names a file that exists, trying each `cd` first as written and then as
---failed. A file moved or deleted since exists under none, so it is resolved
---against the directory the entry recorded, which is right more often than
---the one followed from earlier calls, with each `cd` as written.
---@param path string
---@param text string
---@param at integer
---@param source string
---@param bases string[] from `call_bases`
---@param recorded string? the directory the entry recorded
---@param stored table<string, string>?
---@return string path
---@return string? base the starting directory it was resolved against
local function resolve_any(path, text, at, source, bases, recorded, stored)
  for _, b in ipairs(bases) do
    for _, keep in ipairs { false, true } do
      local r = resolve(path, text, at, source, b, stored, keep)
      if vim.uv.fs_stat(r) then return r, b end
    end
  end
  local b = recorded or bases[1]
  return resolve(path, text, at, source, b, stored), b
end
---The directory a command leaves the shell in, from the first likely starting
---directory under which every `cd` target exists. Otherwise a `cd` to a
---missing directory is taken as failed, which leaves the shell where it was.
---@param cmd string
---@param bases string[] from `call_bases`
---@return string?
local function end_dir(cmd, bases)
  for _, b in ipairs(bases) do
    local dir, found = dir_at(cmd, math.huge, cmd, b)
    if found then return dir end
  end
  return (dir_at(cmd, math.huge, cmd, bases[1], true))
end

-- Whether a message, as bare text, sends the one before it again: the
-- earlier one was cut short, or the two differ only in a small edit.
local function resend(a, b)
  local short, long = a, b
  if #short > #long then
    short, long = long, short
  end
  if #short < 15 then return false end
  if vim.startswith(long, short:sub(1, -4)) then return true end
  local pre, suf = 0, 0
  while pre < #short and short:byte(pre + 1) == long:byte(pre + 1) do
    pre = pre + 1
  end
  while suf < #short - pre and short:byte(#short - suf) == long:byte(#long - suf) do
    suf = suf + 1
  end
  return pre >= 20 and pre + suf >= 0.8 * #long
end

-- The user's own lines of a message, without lines quoting the agent.
local function own_lines(text)
  return table.concat(vim.tbl_filter(function(l) return not vim.startswith(vim.trim(l), '>') end, vim.split(text, '\n', { plain = true })), '\n')
end

-- Repeated requests: the same instruction typed in more than one session or
-- on more than one day, which a skill or rule could carry instead.

-- Words too common to tell two requests apart, and words of agreement, so
-- that "this makes sense" or "generally looks good" is not a request.
local STOP = {}
for w in
  ([[a an the to of in on at for with and or but if so as is are was be been it its this that these those
  i me my we our us you your he she they them there here what which who how why when where do does did done
  can could would should will shall may might must just also very really please lets let s t ll re ve d m
  not no yes ok okay sure then than too into from by about up out over all any some each every more most
  make makes made sense good great looks look nice agree agreed generally thanks thank fine cool right correct]]):gmatch '%S+'
do
  STOP[w] = true
end
-- The most groups and examples a listing shows.
local REPEAT_LIMIT = { groups = 40, examples = 5 }
-- Sentences shorter or longer than these word counts are rarely a request.
local REQUEST_WORDS = { min = 3, max = 25 }
-- How alike two requests' word stems must be: the share of their combined
-- stems that both have, and the fewest stems they must share.
local SAME_REQUEST = { jaccard = 0.5, shared = 2 }

---A typed sentence that may be a request.
---@class Request
---@field ts string when it was typed, in UTC
---@field session string the session's ID
---@field text string the sentence as typed
---@field stems table<string, true> its content words, without endings

---The content words of a sentence, cut to a rough stem so that "changing"
---and "changes" match.
---@param text string
---@return table<string, true>
local function stems(text)
  local set = {}
  for w in text:lower():gmatch "[%a']+" do
    w = w:gsub("'", '')
    if not STOP[w] and #w > 2 then
      local stem = #w > 5 and (w:gsub('ing$', ''):gsub('ed$', ''):gsub('es$', ''):gsub('s$', '')) or w
      set[stem] = true
    end
  end
  return set
end
---The sentences of a typed message that may be requests: the user's own
---lines, without pasted text, cut at line breaks and sentence ends.
---@param m { ts: string, text: string }
---@param session string
---@return Request[]
local function requests_in(m, session)
  local own = own_lines(m.text):gsub('<pasted_content.-</pasted_content[^>]*>', '')
  local list = {}
  for line in own:gmatch '[^\n]+' do
    -- A sentence ends at a mark followed by a space, or at the end of the
    -- line, so a file name such as AGENTS.md or a link does not split it.
    local sentences, from = {}, 1
    for stop, after in line:gmatch '()[%.!%?]+%s+()' do
      table.insert(sentences, line:sub(from, (tonumber(stop) or 1) - 1))
      from = tonumber(after) or from
    end
    table.insert(sentences, line:sub(from))
    for _, sentence in ipairs(sentences) do
      local words = select(2, sentence:gsub('%S+', ''))
      if words >= REQUEST_WORDS.min and words <= REQUEST_WORDS.max then
        table.insert(list, { ts = m.ts, session = session, text = vim.trim(sentence), stems = stems(sentence) })
      end
    end
  end
  return list
end
---Whether two sets of stems are alike enough to be the same request.
---@param a table<string, true>
---@param b table<string, true>
---@return boolean
local function same_request(a, b)
  local shared, total = 0, 0
  for w in pairs(a) do
    total = total + 1
    if b[w] then shared = shared + 1 end
  end
  for w in pairs(b) do
    if not a[w] then total = total + 1 end
  end
  return shared >= SAME_REQUEST.shared and total > 0 and shared / total >= SAME_REQUEST.jaccard
end
---Group requests that share their wording, keeping each group the user made
---in more than one session or on more than one day, most widespread first.
---@param requests Request[] in time order
---@return { requests: Request[], sessions: integer, days: integer }[]
local function repeated(requests)
  local groups = {}
  for _, r in ipairs(requests) do
    local home
    for _, g in ipairs(groups) do
      if same_request(g.requests[1].stems, r.stems) then
        home = g
        break
      end
    end
    if home then
      table.insert(home.requests, r)
    else
      table.insert(groups, { requests = { r } })
    end
  end
  local kept = {}
  for _, g in ipairs(groups) do
    local sessions, days = {}, {}
    for _, r in ipairs(g.requests) do
      sessions[r.session] = true
      -- The day in the user's time zone, as TZ sets it.
      days[tostring(os.date('%m-%d', epoch(r.ts)))] = true
    end
    g.sessions, g.days = vim.tbl_count(sessions), vim.tbl_count(days)
    if g.sessions > 1 or g.days > 1 then table.insert(kept, g) end
  end
  table.sort(kept, function(a, b)
    if a.sessions ~= b.sessions then return a.sessions > b.sessions end
    if a.days ~= b.days then return a.days > b.days end
    return #a.requests > #b.requests
  end)
  return kept
end
-- Whether most words of the shorter message appear in the same order in the
-- other, as when the user edits a message and sends it again. Lines quoting
-- the agent are left out, since two different messages can quote one line.
local function reworded(a, b)
  local wa, wb = {}, {}
  for w in own_lines(a):lower():gmatch '%w+' do
    table.insert(wa, w)
  end
  for w in own_lines(b):lower():gmatch '%w+' do
    table.insert(wb, w)
  end
  if #wa < 4 or #wb < 4 or #wa > 400 or #wb > 400 then return false end
  local prev = {}
  for j = 0, #wb do
    prev[j] = 0
  end
  for i = 1, #wa do
    local cur = { [0] = 0 }
    for j = 1, #wb do
      cur[j] = wa[i] == wb[j] and prev[j - 1] + 1 or math.max(prev[j], cur[j - 1])
    end
    prev = cur
  end
  return prev[#wb] >= 0.8 * math.min(#wa, #wb)
end

-- Session state shared by both harnesses.
local function new_session(harness, path)
  return {
    harness = harness,
    id = vim.fs.basename(path):gsub('%.jsonl$', ''),
    typed = {},
    agent_sent = {},
    commands = {},
    counts = {},
    loaded = {},
    loads = {},
    readds = {},
    skill_commands = 0,
    partial = {},
    before = {},
    last_load = {},
    replies = 0,
    awaiting = {},
    resent = 0,
    replaced = {},
    continued_in = {},
    since_compaction = {},
    ever = {},
    calls = {},
    quiet_calls = {},
    evidence_calls = {},
    comment_calls = {},
    call_dirs = {},
    notes = {},
    unread_lists = {},
    stored = {},
    compactions = 0,
    compaction_times = {},
    range_entries = 0,
    range_copies = 0,
    doc_files = {},
    launches = 0,
    launches_unloaded = {},
    launches_no_guide = {},
    launches_soon = 0,
    stretches_unloaded = {},
    stretches_no_guide = {},
    errors = 0,
    greps = {},
    examples = {},
  }
end
-- Up to 300 characters of text around a regex match, starting at a word
-- boundary before it, so a match deep in a long input still shows.
local function around(text, r)
  local at = (r:match_str(text) or 0) + 1
  local from = math.max(1, at - 100)
  local space = from > 1 and text:find('%s', from)
  if space and space < at then from = space + 1 end
  return (from > 1 and '... ' or '') .. oneline(text:sub(from, from + 600), 300)
end
-- Count a measure and keep an excerpt around the match.
local function count(s, k, ts, text, r)
  s.counts[k] = (s.counts[k] or 0) + 1
  local at = (r:match_str(text) or 0) + 1
  -- Start the excerpt at a word boundary before the match.
  local from = math.max(1, at - 60)
  local space = from > 1 and text:find('%s', from)
  if space and space < at then from = space + 1 end
  local excerpt = oneline(text:sub(from, at + 140), 200)
  table.insert(s.examples, { ts = ts, line = show(ts) .. ' ' .. k .. ': ' .. excerpt })
end
local function measure(s, set, ts, text)
  for k, r in pairs(set) do
    if hit(r, text) then count(s, k, ts, text, r) end
  end
end
-- A skill load always counts for the rule-following checks. It counts toward
-- the session's list of loads only when `active`, that is new and in range.
local function load(s, name, ts, active, readd, partial)
  if type(name) ~= 'string' or name == '' then return end
  name = name:gsub('^[%w%-_]+:', '')
  local prior, ever = s.since_compaction[name], s.ever[name]
  -- A partial read does not count as loading the skill for the checks.
  if not partial then
    s.since_compaction[name], s.ever[name] = true, true
  end
  -- Claude Code records one load more than once: the skill tool call and the
  -- skill text after it, or a skill's name and text after a compaction.
  local at = epoch(ts)
  local same = s.last_load[name] and at - s.last_load[name] <= 60
  s.last_load[name] = at
  -- The full reads a Codex tool call makes, in case its output was cut short.
  if s.call_loads and not partial and not readd then table.insert(s.call_loads, { name = name, prior = prior, ever = ever, counted = active and not same }) end
  if active and not same then
    if not s.loaded[name] then s.loaded[name] = show(ts) end
    local counts = readd and s.readds or partial and s.partial or s.loads
    counts[name] = (counts[name] or 0) + 1
  elseif not active and ts < opts.since then
    s.before[name] = true
  end
end
-- The skill text that Claude Code adds to the conversation when a skill loads.
local function loaded_text(s, text, ts, active, readd)
  for name in text:gmatch 'Base directory for this skill: [^\n]-/([%w%-_]+)\n' do
    load(s, name, ts, active, readd)
  end
end
-- A slash command other than Claude Code's own runs a skill or a project
-- command, which counts as loading it.
local function loaded_by_slash(s, text, ts, active)
  local name = text:match '<command%-name>/?([%w%-_:]+)</command%-name>'
  if name and not BUILTIN[name] then load(s, name, ts, active) end
end
-- A command that prints a skill's SKILL.md. The directory before SKILL.md
-- names the skill, whatever path or variable comes before it.
-- How many lines from the top of a file a command printed: a number,
-- `math.huge` for all of them, or nil for none, as with a pipe into
-- `wc -l`. `seg` is the reading command and `after` the rest of the line
-- after it.
local function head_lines(text) return tonumber(text:match '%f[%w]head%s+%-n%s*(%d+)' or text:match '%f[%w]head%s+%-(%d+)' or 10) end
-- The lines a `sed -n` command prints from the top: its first range when
-- that starts at line 1, or 0.
local function sed_lines(text)
  local a, b = text:match '(%d+),(%d+)p'
  return a and tonumber(a) == 1 and tonumber(b) or 0
end
local function extent(verb, seg, after)
  local lines
  if verb == 'head' then lines = head_lines(seg) end
  if verb == 'tail' or verb == 'awk' and seg:find('NR', 1, true) then lines = 0 end
  if verb == 'sed' and seg:find '%s%-n' then lines = sed_lines(seg) end
  local through = after:match '^%s*|%s*([%w_]+)'
  if through == 'wc' then return nil end
  if through == 'head' then lines = math.min(lines or math.huge, head_lines(after)) end
  if through == 'sed' and after:match '^%s*|%s*sed%s+%-n' then lines = math.min(lines or math.huge, sed_lines(after)) end
  if through == 'tail' or through == 'rg' or through == 'grep' then lines = 0 end
  return lines or math.huge
end
-- The number of lines a file has now, which can differ from when it was read.
local line_counts = {}
local function file_lines(path)
  if type(path) ~= 'string' then return nil end
  if line_counts[path] == nil then
    local f = io.open(path)
    line_counts[path] = f and select(2, f:read('*a'):gsub('\n', '')) or false
    if f then f:close() end
  end
  return line_counts[path] or nil
end
-- 'full' when a read printed the whole file, or at least its first 100
-- lines, since agents read long files in parts; otherwise 'partial'.
local function coverage(lines, path)
  if lines == nil then return nil end
  local total = file_lines(path)
  return (lines >= 100 or total and lines >= total) and 'full' or 'partial'
end
local function skill_path(path, base)
  if not vim.startswith(path, '/') and not vim.startswith(path, '~') and not vim.startswith(path, '$') and base then path = base .. '/' .. path end
  return vim.fs.normalize(path)
end
-- Some skills keep their text in another file, and a short SKILL.md tells
-- the agent to read it, as the second brain's skills do with
-- `references/workflow.md`. Reading that file loads the skill. The path is
-- not resolved through links, since that file can be a link elsewhere.
local pointers = {}
local function pointer_skill(path, base)
  if not vim.startswith(path, '/') and not vim.startswith(path, '~') and base then path = base .. '/' .. path end
  local dir, name, rel = vim.fs.normalize(path):match '^(.*/skills/([%w%-_]+))/(.+)$'
  if not dir or rel == 'SKILL.md' then return nil end
  if pointers[dir] == nil then
    local f = io.open(dir .. '/SKILL.md')
    local text = f and f:read '*a' or ''
    if f then f:close() end
    pointers[dir] = select(2, text:gsub('\n', '')) <= 20 and text or false
  end
  return pointers[dir] and pointers[dir]:find('`' .. rel .. '`', 1, true) and name or nil
end
local function loaded_by_command(s, cmd, ts, active, base)
  local at = 1
  for _, v in ipairs(verbs(cmd)) do
    local from = cmd:find(v.seg, at, true) or at
    at = from + #v.seg
    if READERS[v.verb] and v.seg:find('SKILL.md', 1, true) then
      local lines = extent(v.verb, v.seg, cmd:sub(at))
      for path, name in v.seg:gmatch '([^%s"\'=<>|;&]-([%w%-_]+)/SKILL%.md)' do
        local e = coverage(lines, skill_path(path, base))
        if e then load(s, name, ts, active, false, e == 'partial') end
      end
    elseif READERS[v.verb] and v.seg:find('skills/', 1, true) then
      local lines = extent(v.verb, v.seg, cmd:sub(at))
      for path in v.seg:gmatch '[^%s"\'=<>|;&]*skills/[^%s"\'<>|;&]+' do
        local e = coverage(lines, skill_path(path, base))
        local name = e and pointer_skill(path, base)
        if name then load(s, name, ts, active, false, e == 'partial') end
      end
    end
  end
  local guides = { ['hunk skill show'] = 'hunk-review', ['rex skill show'] = 'rex', ['rex __internal skill'] = 'rex', ['herdr %-%-skill'] = 'herdr' }
  for pattern, name in pairs(guides) do
    local first, last = cmd:find(pattern)
    if first then
      local e = coverage(extent('cat', '', cmd:sub(last + 1):match '^[^|\n;&]*(.*)$'))
      if e then load(s, name, ts, active, false, e == 'partial') end
    end
  end
end
local function typed(s, ts, text)
  local t = vim.trim(text or '')
  if t == '' then return end
  if t:find('<command-name>', 1, true) then
    local cname, args = t:match '<command%-name>([^<]*)</command%-name>', t:match '<command%-args>([^<]*)</command%-args>'
    table.insert(s.commands, show(ts) .. ' ' .. oneline(vim.trim((cname or '?') .. ' ' .. (args or '')), 120))
    if not BUILTIN[(cname or ''):gsub('^/', '')] then s.skill_commands = s.skill_commands + 1 end
    -- Text typed after a slash command is a message too, unless the command
    -- is one of Claude Code's own.
    local name = t:match '<command%-name>/?([%w%-_:]+)</command%-name>'
    t = BUILTIN[name] and '' or vim.trim(t:match '<command%-args>(.-)</command%-args>' or '')
    if t == '' then return end
  end
  -- Codex records answers to its question tool as a tagged list.
  local replies = t:match '^<send_user_message_question_reply>%s*(.-)%s*</send_user_message_question_reply>$'
  if replies then
    local answers = {}
    for _, r in ipairs(type(decoded(replies)) == 'table' and decoded(replies) or {}) do
      if type(r) == 'table' and type(r.answer) == 'string' then table.insert(answers, r.answer) end
    end
    t = table.concat(answers, '\n')
    if t == '' then return end
  end
  -- Other entries that start with a tag are harness notices or shell input
  -- typed with `!`. A Herdr message from another agent starts with `<hc`.
  if t:sub(1, 1) == '<' and not vim.startswith(t, '<pasted_content') and not vim.startswith(t, '<hc from=') then return end
  -- A pasted command line, such as `/compact Keep: ...`, is not a message.
  local pasted = t:match '^<pasted_content[^>]*>%s*/([%w%-]+)'
  if pasted and BUILTIN[pasted] then
    table.insert(s.commands, show(ts) .. ' pasted /' .. pasted)
    return
  end
  for _, p in ipairs(SKIP_PREFIX) do
    if vim.startswith(t, p) then return end
  end
  local m = { ts = ts, text = t, before = s.last_reply, before_ts = s.last_reply_ts, replies = s.replies }
  table.insert(s.typed, m)
  table.insert(s.awaiting, m)
end
-- The agent's first reply after each message still waiting for one.
local function replied(s, text, ts)
  for _, m in ipairs(s.awaiting) do
    m.after, m.after_ts = text, ts
  end
  s.awaiting = {}
  s.last_reply, s.last_reply_ts, s.replies = text, ts, s.replies + 1
end
-- The session's first message, for a session with no title.
local function first_message(s, text)
  local t = vim.trim(text or '')
  if s.first_text or t == '' or t:sub(1, 1) == '<' then return end
  for _, p in ipairs(SKIP_PREFIX) do
    if vim.startswith(t, p) then return end
  end
  s.first_text = t
end
local function doc_edit(s, path, ts)
  for _, skip in ipairs {
    '/%.claude/projects/',
    '/%.claude/plans/',
    '/%.claude/jobs/',
    'CLAUDE_JOB_DIR',
    '^/tmp/',
    '^/var/tmp/',
    '/skills/',
    'SKILL%.md$',
    'AGENTS%.md$',
    'CLAUDE%.md$',
  } do
    if path:find(skip) then return end
  end
  local f = s.doc_files[path] or { edits = 0, unloaded = 0, soon = 0 }
  f.edits = f.edits + 1
  if not s.since_compaction.writing then
    f.unloaded = f.unloaded + 1
    if s.harness == 'codex' and s.ever.writing and s.compacted_at and epoch(ts) - s.compacted_at <= 600 then f.soon = f.soon + 1 end
  end
  s.doc_files[path] = f
end
-- Markdown files that a shell command or script writes directly: sed or perl
-- editing in place, a redirect, tee, or a script's file-writing call. This
-- is a heuristic, so read each listed edit before counting it.
local MD = [=[([^%s'"`;|&<>()]+%.md)%f[^%w_.-]]=]
local WRITERS = {
  [=[Path%(%s*['"`]([^'"`]+%.md)['"`]%s*%)%.write_text%(]=],
  [=[Path%(%s*['"`]([^'"`]+%.md)['"`]%s*%)%.open%(%s*['"][wa]]=],
  [=[writeFileSync%(%s*['"`]]=] .. MD,
  [=[appendFileSync%(%s*['"`]]=] .. MD,
  [=[open%(%s*['"`]]=] .. MD .. [=[['"`]%s*,%s*['"`][wa]]=],
}
local VAR_WRITERS = {
  [=[open%(%s*([%a_][%w_]*)%s*,%s*['"][wa]]=],
  [=[%f[%w_]([%a_][%w_]*)%.write_text%(]=],
  [=[Path%(%s*([%a_][%w_]*)%s*%)%.write_text%(]=],
  [=[writeFileSync%(%s*([%a_][%w_]*)%s*,]=],
}
---A Markdown path that a command or script writes, with where it was found,
---so that the `cd` commands before it can be applied.
---@class WriteMatch
---@field path string the path as written
---@field text string the command or script text it was found in
---@field at integer where in `text` it was found

---@param cmds string[] the call's shell commands
---@param source string the whole call
---@return WriteMatch[]
local function script_writes(cmds, source)
  ---@type WriteMatch[]
  local found = {}
  ---@param path string
  ---@param text string
  ---@param at integer|string a position, which the language server types as
  ---  a string when it comes from a `()` capture in `gmatch`
  local function add(path, text, at)
    table.insert(found, {
      path = path,
      text = text,
      at = tonumber(at) --[[@as integer]],
    })
  end
  -- The filled commands, so that a script given its file as an argument can
  -- be credited below.
  local filled = {}
  for _, raw in ipairs(cmds) do
    local cmd = fill(raw, source)
    table.insert(filled, cmd)
    local from = 1
    for _, v in ipairs(verbs(cmd)) do
      local seg = v.seg
      local seg_at = cmd:find(seg, from, true) or from
      from = seg_at + #seg
      local writes = (v.verb == 'sed' or v.verb == 'perl') and seg:find '%s%-[%w]*i' or v.verb == 'tee'
      for at, path in (writes and seg or ''):gmatch('()' .. MD) do
        add(path, cmd, seg_at + at - 1)
      end
    end
    for at, path in cmd:gmatch('()[^%d&]>>?%s*[\'"]?' .. MD) do
      add(path, cmd, at)
    end
  end
  -- A script tool, such as Codex's `exec`, quotes each shell command inside
  -- its own source, so a `cd` there applies only within that command.
  local scripted = source ~= table.concat(cmds, '\n')
  ---Credit a path found in the whole source to the command that holds it.
  ---@param path string
  ---@param at integer|string where in `source` it was found
  local function add_from_source(path, at)
    for _, cmd in ipairs(scripted and filled or {}) do
      local i = cmd:find(path, 1, true)
      if i then return add(path, cmd, i) end
    end
    add(path, source, at)
  end
  for _, w in ipairs(WRITERS) do
    for at, path in source:gmatch('()' .. w) do
      add_from_source(path, at)
    end
  end
  -- A write through a variable that the same script set to a Markdown path,
  -- or to one of the script's arguments, such as `python3 - doc.md <<EOF`.
  -- A path built from a loop's variable, as in `for f in ["a.md", "b.md"]:`
  -- followed by `p = Path(f)`, takes each Markdown name the script lists.
  local from_args = source:find [=[open%(%s*sys%.argv%[%d+%]%s*,%s*['"][wa]]=] ~= nil
  -- A path taken from a variable is credited at the write call, which runs
  -- in the directory of the command that started the script.
  for _, w in ipairs(VAR_WRITERS) do
    for call_at, var in source:gmatch('()' .. w) do
      local def = '%f[%w_]' .. var .. '%s*=%s*'
      local path = source:match(def .. '[%w_.]*Path%(%s*[\'"]([^\'"]+%.md)[\'"]') or source:match(def .. '[\'"]([^\'"]+%.md)[\'"]')
      if path then add_from_source(path, call_at) end
      local loop_var = source:match(def .. '[%w_.]*Path%(%s*([%a_][%w_]*)%s*%)')
      if loop_var and source:find('%f[%w_]for%s[^\n]-%f[%w_]' .. loop_var .. '%f[^%w_][^\n]-%sin%s') then
        for name in source:gmatch [=[[%(%[,]%s*['"]([^'"%s]+%.md)['"]]=] do
          add_from_source(name, call_at)
        end
      end
      if source:find(def .. '[%w_.(]*sys%.argv%[%d+%]') then from_args = true end
    end
  end
  for _, cmd in ipairs(from_args and filled or {}) do
    local from = 1
    for _, v in ipairs(verbs(cmd)) do
      local seg_at = cmd:find(v.seg, from, true) or from
      from = seg_at + #v.seg
      if v.verb:match '^python' or v.verb == 'uv' then
        for at, path in v.seg:gmatch('()' .. MD) do
          add(path, cmd, seg_at + at - 1)
        end
      end
    end
  end
  return found
end
-- Tools that publish prose outside the file system, by name.
local WRITE_TOOLS = {
  'DocWrite',
  'Editor$',
  'WriteActions$',
  'AddComment$',
  'Comment$',
  'post_message',
  'edit_message',
  'send_email',
  'draft_message',
  'reply_comment',
  'create_comment',
}
-- Commands whose exit code 1 means that nothing matched or a test was false,
-- not that the command failed, when they end the call.
local QUIET = { rg = true, grep = true, ugrep = true, egrep = true, fgrep = true, test = true, diff = true, cmp = true }
local function quiet_failure(cmds)
  local list = cmds[#cmds] and verbs(cmds[#cmds]) or {}
  local v = list[#list]
  if not v then return false end
  if QUIET[v.verb] then return true end
  if v.verb == 'jq' and (v.seg:find '%s%-%a*e%f[%A]' or v.seg:find '%-%-exit%-status') then return true end
  return v.verb == 'git' and (v.seg:find '%-%-exit%-code' or v.seg:find '%-%-quiet' or v.seg:find '%-%-is%-ancestor') and true or false
end
-- Text that agents typed into other terminals, collected from every session.
local sent_by_agents = {}
---Whether a tool call reads earlier friction evidence: an agent's saved
---memories or this script's output. Those quote old shell failures and
---editor names, so their results are not measured again.
---@param input any the call's decoded input
---@return boolean
local function reads_evidence(input)
  local text = str(input)
  return text:find '/%.claude/projects/[^/]+/memory/' ~= nil or text:find('.codex/memories', 1, true) ~= nil or text:find('scan.lua', 1, true) ~= nil
end
-- A tool call. Skill loads always update the session state; `active` says
-- whether the call also counts toward this scan.
local function tool_call(s, ts, name, input, active)
  input = decoded(input)
  local cmds = commands_of(input)
  s.last_call_quiet = quiet_failure(cmds)
  -- Values a Codex script keeps for later calls, even before the range.
  if type(input) == 'string' then remember_stores(input, s.stored) end
  if name == 'Skill' and type(input) == 'table' then load(s, input.skill, ts, active) end
  if name == 'Read' and type(input) == 'table' and type(input.file_path) == 'string' then
    local lines = (tonumber(input.offset) or 0) > 1 and 0 or input.limit ~= nil and (tonumber(input.limit) or 0) or math.huge
    local partial = coverage(lines, input.file_path) == 'partial'
    load(s, input.file_path:match '([%w%-_]+)/SKILL%.md$' or pointer_skill(input.file_path), ts, active, false, partial)
  end
  local bases = call_bases(s, input)
  local base = bases[1]
  -- Claude Code's shell keeps the directory a command ends in for the next
  -- call, once the result shows that the command worked.
  s.last_call_dir = name == 'Bash' and cmds[1] and end_dir(cmds[1], bases) or nil
  s.last_call_evidence = reads_evidence(input)
  -- An agent lists the comments on its own review. Other Hunk commands can
  -- print every open review, including another session's.
  s.last_call_comments = str(input):find('comment list', 1, true) ~= nil
  for _, cmd in ipairs(cmds) do
    local dir = first_cd { cmd }
    if dir and dir:find('$', 1, true) then dir = nil end
    if dir and not dir:match '^[/~]' and base then dir = base .. '/' .. dir end
    loaded_by_command(s, cmd, ts, active, dir or base)
  end
  -- A reader command inside a loop that takes its path from the loop's
  -- variable reads each SKILL.md the same call names.
  local source = type(input) == 'string' and input or table.concat(cmds, '\n')
  local loops = source:find '%f[%w]for%f[^%w]' or source:find('.map(', 1, true) or source:find('.forEach(', 1, true)
  for _, cmd in ipairs(loops and cmds or {}) do
    for _, v in ipairs(verbs(cmd)) do
      if READERS[v.verb] and v.seg:find('$', 1, true) and not v.seg:find('SKILL.md', 1, true) then
        for skill in source:gmatch '([%w%-_]+)/SKILL%.md' do
          load(s, skill, ts, active)
        end
      end
    end
  end
  if not active then return end
  -- One tool call counts as one launch, however many of its strings match.
  local counted_launch = false
  for _, cmd in ipairs(cmds) do
    -- A sleep inside a polling loop waits on a condition, which is fine.
    if not cmd:find('while ', 1, true) and not cmd:find('until ', 1, true) and not cmd:find('for ', 1, true) then measure(s, CM, ts, cmd) end
    local launched = false
    -- Join lines continued with a trailing backslash before testing each one.
    for line in cmd:gsub('\\\n', ' '):gmatch '[^\n]+' do
      launched = launched or hit(LAUNCH, line) and hit(HUNK_RE, expand(line, cmd))
    end
    if launched and not counted_launch then
      counted_launch = true
      s.launches = s.launches + 1
      -- The workflow asks for both skills before a review: its own
      -- procedure and Hunk's bundled guide.
      local after = s.compacted_at and epoch(ts) - s.compacted_at
      local soon = s.harness == 'codex' and after and after <= 600
      -- A Codex compaction can keep a skill read before it, so a flag soon
      -- after one may be a false alarm. A skill never read in the session
      -- cannot have been kept.
      local function note(skill)
        if not s.ever[skill] then return ' (never read in this session)' end
        return soon and ' (within 10 minutes after a compaction)' or ''
      end
      local review, guide = s.since_compaction['development-review'], s.since_compaction['hunk-review']
      local stretch = s.compacted_at or 0
      if not review then
        table.insert(s.launches_unloaded, show(ts) .. note 'development-review')
        s.stretches_unloaded[stretch] = true
      end
      if not guide then
        table.insert(s.launches_no_guide, show(ts) .. note 'hunk-review')
        s.stretches_no_guide[stretch] = true
      end
      local uncertain = not review and s.ever['development-review'] or not guide and s.ever['hunk-review']
      if soon and uncertain then s.launches_soon = s.launches_soon + 1 end
    end
    for _, v in ipairs(verbs(cmd)) do
      if SENDERS[v.verb] then
        table.insert(sent_by_agents, bare(cmd))
        break
      end
    end
  end
  if (name == 'Edit' or name == 'Write' or name == 'MultiEdit') and type(input) == 'table' and type(input.file_path) == 'string' then
    local path = resolve(input.file_path, '', 1, '', base)
    if path and input.file_path:match '%.md$' then doc_edit(s, path, ts) end
  end
  -- Each Markdown file this call writes, counted once per call. A write after
  -- a failed `cd` did not happen.
  local written = {}
  -- A path that names a file only from another starting directory shows
  -- where the shell really was, so the scan follows the shell from there.
  local recorded = name == 'Bash' and s.entry_cwd or nil
  local function add_written(path, text, at)
    local r, b = resolve_any(path, text, at, source, bases, recorded, s.stored)
    if not r then return end
    written[r] = true
    if name == 'Bash' and b and b ~= base and vim.uv.fs_stat(r) then
      s.shell_dir, base = b, b
      s.last_call_dir = end_dir(cmds[1], { b })
    end
  end
  for at, raw in source:gmatch '()%*%*%* [AU][a-z]+ File: ([^\n\\"\']-%.md)%f[^%w_.-]' do
    add_written(vim.trim(raw), source, at)
  end
  for _, w in ipairs(script_writes(cmds, source)) do
    add_written(w.path, w.text, w.at)
  end
  for _, cmd in ipairs(cmds) do
    for _, v in ipairs(verbs(cmd)) do
      if v.verb == 'cr' and v.seg:find '%-%-description' then written['cr --description'] = true end
      if v.verb == 'gh' and v.seg:find '%-%-body' then written['gh --body'] = true end
    end
  end
  -- A tool that writes a document, comment, or message somewhere else,
  -- unless the call only lists or reads.
  local function write_tool(tool, action)
    local a = type(action) == 'string' and action:lower() or ''
    if a:match '^list' or a:match '^get' or a:match '^read' or a:match '^search' then return end
    for _, w in ipairs(WRITE_TOOLS) do
      -- Name a tool without its server, which harnesses spell differently.
      if type(tool) == 'string' and tool:find(w) then written['tool ' .. tool:gsub('^.*__', '')] = true end
    end
  end
  write_tool(name, type(input) == 'table' and (input.action or input.operation or input.mode))
  -- A script tool, such as Codex's `exec`, calls other tools as
  -- `tools.NAME({...})`.
  for tool, args in str(input):gmatch 'tools%.([%w_]+)%s*(%b())' do
    write_tool(tool, args:match '^%(%s*{[^{}]-action["\\]*%s*:%s*\\?["\']([%w%-_]+)' or '')
  end
  for path in pairs(written) do
    doc_edit(s, path, ts)
  end
  if GREP then
    -- Match the commands found in the call and also its whole input, since
    -- a plain-text input such as a patch yields only fragments as commands.
    local label = type(name) == 'string' and name .. ': ' or ''
    local text, raw = label .. (#cmds > 0 and table.concat(cmds, '\n') or str(input)), label .. str(input)
    local shown = hit(GREP, text) and text or hit(GREP, raw) and raw
    if shown then table.insert(s.greps, show(ts) .. ' TOOL ' .. around(shown, GREP)) end
  end
end
---@param s table the session
---@param ts string
---@param text string the result as plain text
---@param is_error boolean? whether the call failed
---@param evidence boolean? whether the call read earlier friction evidence
local function tool_result(s, ts, text, is_error, evidence)
  if is_error then s.errors = s.errors + 1 end
  if not evidence then measure(s, RM, ts, text) end
  if GREP and hit(GREP, text) then table.insert(s.greps, show(ts) .. ' RES  ' .. around(text, GREP)) end
end
-- Codex shortens long tool output and says so. A full skill read whose
-- output was shortened counts as a partial read instead.
local function shortened(s, id, raw)
  local loads = id and s.calls[id]
  if not loads then return end
  s.calls[id] = nil
  if not raw:find('Warning: truncated output', 1, true) then return end
  for _, l in ipairs(loads) do
    if not l.prior then s.since_compaction[l.name] = nil end
    if not l.ever then s.ever[l.name] = nil end
    if l.counted and s.loads[l.name] then
      s.loads[l.name] = s.loads[l.name] > 1 and s.loads[l.name] - 1 or nil
      s.partial[l.name] = (s.partial[l.name] or 0) + 1
    end
  end
end
local function compact(s, active, ts)
  if active then
    s.compactions = s.compactions + 1
    table.insert(s.compaction_times, show(ts))
  elseif ts < opts.since then
    s.compacted_before = show(ts)
  end
  s.since_compaction = {}
  s.compacted_at = epoch(ts)
end

---The text of a Claude Code tool result, whose content is a string or a list
---of text blocks.
---@param content any
---@return string
local function result_text(content)
  if type(content) == 'string' then return content end
  local parts = {}
  for _, b in ipairs(type(content) == 'table' and content or {}) do
    if type(b) == 'table' and type(b.text) == 'string' then table.insert(parts, b.text) end
  end
  return table.concat(parts, '\n')
end
---Follow Claude Code's shell to the directory a command left it in. The
---shell keeps it when the command worked, and the result says so when the
---harness moved the shell back to the session's directory.
---@param s table the session
---@param id string? the call's ID
---@param text string the call's result
---@param is_error boolean? whether the call failed
local function follow_shell(s, id, text, is_error)
  local dir = id and s.call_dirs[id]
  if id then s.call_dirs[id] = nil end
  local reset = text:match 'Shell cwd was reset to ([^\n]+)'
  if reset then
    s.shell_dir = vim.trim(reset)
  elseif dir and not is_error then
    s.shell_dir = dir
  end
end

---A comment the user wrote in a Hunk review.
---@class ReviewComment
---@field ts string when the user wrote it, in UTC
---@field text string
---@field file string? the file it is on
---@field tags string[]? the measures it matched

-- Each review comment counts once, however often agents list it.
local seen_comments = {}
---The decoded value of a string field in JSON text, or nil.
---@param chunk string
---@param key string
---@return string?
local function json_string(chunk, key)
  local _, quote = chunk:find('"' .. key .. '"%s*:%s*"')
  if not quote then return nil end
  local i = quote + 1
  while i <= #chunk do
    local c = chunk:sub(i, i)
    if c == '"' then
      local ok, v = pcall(vim.json.decode, chunk:sub(quote, i))
      return ok and type(v) == 'string' and v or nil
    end
    i = i + (c == '\\' and 2 or 1)
  end
  return nil
end
---Keep the comments the user wrote in Hunk within the range, from the
---`comments` list that `hunk session comment list --json` prints in a tool
---result. Other lists in the same output, such as the `reviewNotes` of every
---open review that `hunk session list` prints, are left out. Hunk prints each
---comment's `noteId` first, and the user's start with `user:`. A comment
---counts by when the user wrote it, not when an agent listed it. A bracket
---inside a comment's text can cut its list short.
---@param s table the session
---@param text string the tool result
---@return boolean listed whether the text holds a `comments` list, even an empty one
local function review_comments(s, text)
  local listed = false
  for list in text:gmatch '"comments"%s*:%s*(%b[])' do
    listed = true
    local starts = {}
    for at in list:gmatch '()"noteId"%s*:%s*"user:' do
      table.insert(starts, at)
    end
    for i, at in ipairs(starts) do
      local chunk = list:sub(at, (starts[i + 1] or #list + 1) - 1)
      local id, created = chunk:match '"noteId"%s*:%s*"([^"]+)"', chunk:match '"createdAt"%s*:%s*"([^"]+)"'
      local body = json_string(chunk, 'body')
      local key = id and created and id .. '|' .. created
      if key and body and not seen_comments[key] then
        seen_comments[key] = true
        ---@type ReviewComment
        local comment = { ts = created, text = body, file = chunk:match '"filePath"%s*:%s*"([^"]+)"' }
        if in_range(created) then table.insert(s.notes, comment) end
      end
    end
  end
  return listed
end
---Note a comment listing the script could not read, unless the call failed,
---so that a review can read it by hand.
---@param s table the session
---@param ts string
---@param text string the call's result
---@param failed boolean? whether the call failed
local function unread_list(s, ts, text, failed)
  if failed or text:find('No active Hunk session', 1, true) then return end
  table.insert(s.unread_lists, { ts = ts, text = text })
end

-- A continued or resumed session copies entries from the session it came
-- from. Each entry counts once, in the first file read that contains it; see
-- the reading order below.
local seen_entries = {}
-- The start of each agent reply, with where it was sent, so a background job
-- that left no transcript can be matched by its saved last reply.
local reply_at = {}
local function remember_reply(s, ts, text)
  local key = bare(text or ''):sub(1, 60)
  if #key >= 40 and not reply_at[key] then reply_at[key] = { id = s.id, ts = ts } end
end
local function read(path, harness)
  local s = new_session(harness, path)
  for line in io.lines(path) do
    local ok, d = pcall(vim.json.decode, line, { luanil = { object = true, array = true } })
    if ok and type(d) == 'table' then
      local ts = d.timestamp or ''
      local key = d.uuid or (ts .. '|' .. #line .. '|' .. line:sub(1, 200))
      local fresh = not seen_entries[key]
      seen_entries[key] = true
      local active = fresh and in_range(ts)
      -- Entries in the range, and how many of them were already counted in
      -- a continuation, so a session with nothing to count can say why.
      -- Entries without an ID, such as request logs, are bookkeeping.
      if in_range(ts) and (d.uuid or harness == 'codex') then
        s.range_entries = s.range_entries + 1
        if not fresh then s.range_copies = s.range_copies + 1 end
      end
      if harness == 'claude' then
        s.cwd = s.cwd or d.cwd
        -- An entry's recorded directory can differ from the shell's, before or
        -- after a `cd` the shell kept, so the shell is also followed from the
        -- session's directory; see `follow_shell` and `call_bases`.
        s.shell_dir = s.shell_dir or d.cwd
        s.entry_cwd = d.cwd or s.entry_cwd
        s.start = s.start or (ts ~= '' and ts or nil)
        local a = type(d.attachment) == 'table' and d.attachment or {}
        if d.type == 'continued-in' and d.continuedInSessionId then
          table.insert(s.continued_in, d.continuedInSessionId)
        elseif d.type == 'custom-title' and d.customTitle then
          s.custom_title = d.customTitle
        elseif d.type == 'ai-title' and d.aiTitle then
          s.ai_title = d.aiTitle
        elseif d.isCompactSummary then
          compact(s, active, ts)
        elseif d.type == 'attachment' and a.type == 'invoked_skills' then
          for _, sk in ipairs(type(a.skills) == 'table' and a.skills or {}) do
            load(s, type(sk) == 'table' and sk.name, ts, active, true)
          end
          loaded_text(s, plain(d.rendered or a), ts, active, true)
        elseif d.type == 'attachment' and a.type == 'queued_command' then
          -- A prompt the user typed while the agent was busy.
          local human = a.humanTurn or (type(a.origin) == 'table' and a.origin.kind == 'human')
          if active and a.commandMode == 'prompt' and human then typed(s, ts, plain(a.prompt)) end
        elseif d.type == 'user' then
          local c = d.message and d.message.content
          if type(c) == 'string' then c = { { type = 'text', text = c } } end
          for _, b in ipairs(c or {}) do
            if b.type == 'text' then
              loaded_text(s, b.text or '', ts, active)
              loaded_by_slash(s, b.text or '', ts, active)
              if not d.isMeta then first_message(s, b.text) end
              if active and not d.isMeta then typed(s, ts, b.text or '') end
            elseif b.type == 'tool_result' then
              local raw = result_text(b.content)
              follow_shell(s, b.tool_use_id, raw, b.is_error)
              -- A list piped into another format, such as through `jq`, keeps
              -- no note IDs or times to count by.
              if s.comment_calls[b.tool_use_id] and not review_comments(s, raw) and active then unread_list(s, ts, raw, b.is_error) end
            end
            if b.type == 'tool_result' and active then
              local text = plain(b.content)
              -- The user's answers to the question tool, without the questions.
              if
                vim.startswith(text, 'Your questions have been answered')
                or vim.startswith(text, 'User has answered your question')
                or vim.startswith(text, 'The user answered')
              then
                local answers = {}
                for answer in text:gmatch '"=%s*"(.-)"' do
                  table.insert(answers, answer)
                end
                if #answers > 0 then typed(s, ts, table.concat(answers, '\n')) end
              end
              local quiet = s.quiet_calls[b.tool_use_id] and text:find '^Exit code 1%f[%D]'
              tool_result(s, ts, text, b.is_error and not quiet, s.evidence_calls[b.tool_use_id])
            end
          end
        elseif d.type == 'assistant' then
          for _, b in ipairs(d.message and d.message.content or {}) do
            if b.type == 'tool_use' then
              tool_call(s, ts, b.name, b.input, active)
              if b.id and s.last_call_quiet then s.quiet_calls[b.id] = true end
              if b.id and s.last_call_evidence then s.evidence_calls[b.id] = true end
              if b.id and s.last_call_comments then s.comment_calls[b.id] = true end
              if b.id and s.last_call_dir then s.call_dirs[b.id] = s.last_call_dir end
            elseif b.type == 'text' then
              if active then measure(s, AM, ts, b.text or '') end
              replied(s, b.text, ts)
              remember_reply(s, ts, b.text)
            end
          end
        end
      else
        local p = d.payload or {}
        if d.type == 'session_meta' then
          if type(p.source) == 'table' then return nil end -- a subagent session
          s.cwd, s.start, s.thread = s.cwd or p.cwd, s.start or ts, s.thread or p.id
        elseif d.type == 'compacted' then
          -- The summary is encrypted, so treat earlier skill reads as gone.
          compact(s, active, ts)
        elseif d.type == 'response_item' then
          if p.type == 'function_call_output' or p.type == 'custom_tool_call_output' then
            shortened(s, p.call_id, str(p.output or ''))
            -- The output can wrap the command's output in JSON of its own.
            if s.comment_calls[p.call_id] then
              local text = plain(decoded(p.output or ''))
              local listed = review_comments(s, str(p.output or ''))
              listed = review_comments(s, text) or listed
              local failed = str(p.output or ''):find 'exited with code [1-9]' ~= nil
              if not listed and active then unread_list(s, ts, text, failed) end
            end
          end
          if p.type == 'function_call' or p.type == 'custom_tool_call' then
            s.call_loads = {}
            tool_call(s, ts, p.name, p.arguments or p.input or '', active)
            if p.call_id and #s.call_loads > 0 then s.calls[p.call_id] = s.call_loads end
            if p.call_id and s.last_call_quiet then s.quiet_calls[p.call_id] = true end
            if p.call_id and s.last_call_evidence then s.evidence_calls[p.call_id] = true end
            if p.call_id and s.last_call_comments then s.comment_calls[p.call_id] = true end
            s.call_loads = nil
          elseif p.type == 'message' and p.role == 'assistant' then
            local t = plain(p.content)
            if active then measure(s, AM, ts, t) end
            replied(s, t, ts)
            remember_reply(s, ts, t)
          elseif p.type == 'message' and p.role == 'user' and not active then
            for _, b in ipairs(p.content or {}) do
              if b.type == 'input_text' then first_message(s, b.text) end
            end
          elseif not active then
            -- Already counted, or outside the time range.
          elseif p.type == 'message' and p.role == 'user' then
            for _, b in ipairs(p.content or {}) do
              if b.type == 'input_text' then
                first_message(s, b.text)
                typed(s, ts, b.text or '')
              end
            end
          elseif p.type == 'function_call_output' or p.type == 'custom_tool_call_output' then
            local raw = str(p.output or '')
            local failed = raw:find 'exited with code [1-9]' or raw:find 'exit_code[\\"]*:%s*[1-9]'
            local quiet = s.quiet_calls[p.call_id] and (raw:find 'exited with code 1%f[%D]' or raw:find 'exit_code[\\"]*:%s*1%f[%D]')
            tool_result(s, ts, plain(decoded(p.output or '')), failed and not quiet, s.evidence_calls[p.call_id])
          end
        end
      end
    end
  end
  return s
end

local home = vim.uv.os_homedir()
-- Codex keeps thread names apart from the transcripts; the last entry wins.
local codex_titles = {}
if vim.uv.fs_stat(home .. '/.codex/session_index.jsonl') then
  for line in io.lines(home .. '/.codex/session_index.jsonl') do
    local ok, d = pcall(vim.json.decode, line, { luanil = { object = true, array = true } })
    if ok and type(d) == 'table' and d.id and d.thread_name then codex_titles[d.id] = d.thread_name end
  end
end
local floor = epoch(opts.since)
local files, files_by_id = {}, {}
local function add(pattern, harness)
  for _, p in ipairs(vim.fn.glob(home .. pattern, false, true)) do
    files_by_id[vim.fs.basename(p):gsub('%.jsonl$', '')] = true
    local st = vim.uv.fs_stat(p)
    local skip = not st or st.mtime.sec < floor
    for _, x in ipairs(opts.exclude) do
      if p:find(x, 1, true) then skip = true end
    end
    if not skip then table.insert(files, { path = p, harness = harness, mtime = st.mtime.sec }) end
  end
end
add('/.claude/projects/*/*.jsonl', 'claude')
add('/.codex/sessions/*/*/*/*.jsonl', 'codex')
-- A copied entry belongs to the session that continued. Claude Code links a
-- session to its continuation, so read continuations first; otherwise read
-- the most recently modified file first.
local parent, linked_at = {}, {}
for _, f in ipairs(files) do
  if f.harness == 'claude' then
    local id = vim.fs.basename(f.path):gsub('%.jsonl$', '')
    for line in io.lines(f.path) do
      if line:find('"continued-in"', 1, true) then
        local child = line:match '"continuedInSessionId":"([^"]+)"'
        if child then
          parent[child], linked_at[child] = id, line:match '"timestamp":"([^"]+)"'
        end
      end
    end
  end
end
local function depth(f)
  local id, n = vim.fs.basename(f.path):gsub('%.jsonl$', ''), 0
  while parent[id] and n < 50 do
    id, n = parent[id], n + 1
  end
  return n
end
for _, f in ipairs(files) do
  f.depth = depth(f)
end
table.sort(files, function(a, b)
  if a.depth ~= b.depth then return a.depth > b.depth end
  return a.mtime > b.mtime
end)

local read_sessions, by_id = {}, {}
for _, f in ipairs(files) do
  local s = read(f.path, f.harness)
  if s then
    table.insert(read_sessions, s)
    by_id[s.id] = s
  end
end
for _, s in ipairs(read_sessions) do
  for _, id in ipairs(s.continued_in) do
    if by_id[id] then by_id[id].continues = s.id end
  end
end

-- Sort typed messages into the user's own and those an agent sent, then
-- measure the user's own.
local sent_blob = table.concat(sent_by_agents, '\n')
local seen_messages, sessions, quiet, total = {}, {}, {}, { typed = 0, comments = 0, agent_sent = 0, resent = 0 }
for _, s in ipairs(read_sessions) do
  local kept = {}
  for _, m in ipairs(s.typed) do
    -- Also drop a message typed again at the same minute in another file.
    local key = m.ts:sub(1, 16) .. m.text
    if not seen_messages[key] then
      seen_messages[key] = true
      -- Both ends must match, so a user quoting an agent's text still counts.
      -- Herdr marks text that one of its terminals sent with an hc tag.
      local b = bare(m.text)
      local tagged = m.text:match '^<pasted_content[^>]*>%s*<hc from=' or m.text:match '^<hc from='
      if tagged or #b >= 30 and sent_blob:find(b:sub(1, 100), 1, true) and sent_blob:find(b:sub(-60), 1, true) then
        table.insert(s.agent_sent, m)
      else
        table.insert(kept, m)
      end
    end
  end
  -- A message sent again within two minutes with nearly the same text
  -- replaces the one before it.
  local collapsed = {}
  for _, m in ipairs(kept) do
    local prev = collapsed[#collapsed]
    local b, pb = bare(m.text), prev and bare(prev.text)
    local close = prev and epoch(m.ts) - epoch(prev.ts) <= 120
    if close and (resend(pb, b) or m.replies == prev.replies and reworded(prev.text, m.text)) then
      m.before, m.before_ts = prev.before, prev.before_ts
      collapsed[#collapsed] = m
      s.resent = s.resent + 1
      table.insert(s.replaced, prev)
    else
      table.insert(collapsed, m)
    end
  end
  kept = collapsed
  s.typed = kept
  for _, m in ipairs(kept) do
    m.tags = {}
    local own = own_lines(m.text)
    for _, k in ipairs(USER_MEASURES) do
      if hit(UM[k], own) then
        table.insert(m.tags, k)
        count(s, k, m.ts, own, UM[k])
      end
    end
  end
  -- The user's Hunk comments get the same measures, counted apart from typed
  -- messages so that rates per typed message stay comparable.
  table.sort(s.notes, function(a, b) return a.ts < b.ts end)
  for _, n in ipairs(s.notes) do
    n.tags = {}
    local own = own_lines(n.text)
    for _, k in ipairs(USER_MEASURES) do
      if hit(UM[k], own) then
        table.insert(n.tags, k)
        count(s, 'comment ' .. k, n.ts, own, UM[k])
      end
    end
  end
  local wanted = not opts.session or s.id:find(opts.session, 1, true)
  local active_session = #kept > 0 or #s.notes > 0 or #s.agent_sent > 0 or s.skill_commands > 0 or next(s.counts) or next(s.doc_files) or s.launches > 0
  -- The totals cover every matching session; --grep prints only those with a match.
  if wanted and active_session then
    total.typed = total.typed + #s.typed
    total.comments = total.comments + #s.notes
    total.agent_sent = total.agent_sent + #s.agent_sent
    total.resent = total.resent + s.resent
    for k, v in pairs(s.counts) do
      total[k] = (total[k] or 0) + v
    end
  end
  if wanted and (GREP and #s.greps > 0 or not GREP and active_session) then table.insert(sessions, s) end
  if wanted and not GREP and not active_session and s.range_entries > 0 then
    local why = s.range_copies == s.range_entries and 'all its entries in the range are copies counted in its continuation'
      or 'nothing to count, such as only built-in commands or shell input'
    table.insert(quiet, s.id:sub(1, 8) .. ' (' .. why .. ')')
  end
end
table.sort(sessions, function(a, b) return (a.start or '') < (b.start or '') end)

-- A Claude Code background job keeps its last reply in its state file. When
-- that reply also appears in a transcript, the job probably did no new work.
local function job_note(id)
  local f = io.open(home .. '/.claude/jobs/' .. id:sub(1, 8) .. '/state.json')
  if not f then return '' end
  local ok, d = pcall(vim.json.decode, f:read '*a', { luanil = { object = true, array = true } })
  f:close()
  if not ok or type(d) ~= 'table' or type(d.detail) ~= 'string' or #bare(d.detail) < 40 then return '' end
  local seen = reply_at[bare(d.detail):sub(1, 60)]
  local ran = type(d.createdAt) == 'string' and type(d.updatedAt) == 'string' and (' that ran from %s to %s'):format(show(d.createdAt), show(d.updatedAt)) or ''
  if seen then
    return ('; it was a background job%s, and its last reply matches %s at %s, so it probably did no new work'):format(ran, seen.id:sub(1, 8), show(seen.ts))
  end
  return ('; it was a background job%s, and its last reply is in no transcript, so its work is missing'):format(ran)
end
local now = os.date '!%Y-%m-%dT%H:%M'
out(('Range: %s to %s, shown in %s. Scanned at %s.'):format(show(opts.since), show(opts['until'] or now), os.date '%Z', show(now)))
out 'Sessions that are still running can change these counts between runs.'
if #opts.exclude > 0 then out('Excluded sessions: ' .. table.concat(opts.exclude, ', ')) end
if #quiet > 0 then out_list('Sessions with entries in the range that are not listed: ', quiet) end
out ''
-- With --repeats, list only the requests the user repeated.
if opts.repeats then
  local requests = {}
  for _, s in ipairs(sessions) do
    for _, m in ipairs(s.typed) do
      vim.list_extend(requests, requests_in(m, s.id))
    end
  end
  table.sort(requests, function(a, b) return a.ts < b.ts end)
  local groups = repeated(requests)
  out(('Repeated requests: %d groups, from %d sentences in %d typed messages'):format(#groups, #requests, total.typed))
  for i, g in ipairs(groups) do
    if i > REPEAT_LIMIT.groups then
      out(('\n  (%d more groups; narrow the range to see them)'):format(#groups - REPEAT_LIMIT.groups))
      break
    end
    out(('\n  %d times in %d sessions on %d days'):format(#g.requests, g.sessions, g.days))
    for n, r in ipairs(g.requests) do
      if n > REPEAT_LIMIT.examples then
        out(('    (%d more)'):format(#g.requests - REPEAT_LIMIT.examples))
        break
      end
      out(('    %s %s %s'):format(show(r.ts), short_id(r.session), oneline(r.text, 160)))
    end
  end
  return
end
for _, s in ipairs(sessions) do
  local names, earlier = {}, {}
  for name, when in pairs(s.loaded) do
    local parts = {}
    if s.loads[name] then table.insert(parts, ('%d loaded'):format(s.loads[name])) end
    if s.partial[name] then table.insert(parts, ('%d partial read%s'):format(s.partial[name], s.partial[name] == 1 and '' or 's')) end
    if s.readds[name] then table.insert(parts, ('%d re-added after a compaction'):format(s.readds[name])) end
    table.insert(names, ('%s at %s (%s)'):format(name, when, table.concat(parts, ', ')))
  end
  for name in pairs(s.before) do
    if not s.loaded[name] then table.insert(earlier, name) end
  end
  table.sort(names)
  table.sort(earlier)
  local title = s.custom_title or s.ai_title or codex_titles[s.thread or '']
  local first = s.typed[1] and 'untitled, first message in the range "' .. oneline(s.typed[1].text, 60) .. '"'
  title = title and '"' .. title .. '"' or first or s.first_text and 'untitled, first message "' .. oneline(s.first_text, 60) .. '"' or 'untitled'
  out(('== %s %s %s'):format(s.harness, s.id, title))
  out(('   cwd %s  started %s'):format(s.cwd or '?', s.start and show(s.start) or '?'))
  if s.continues then
    local job = vim.uv.fs_stat(home .. '/.claude/jobs/' .. s.id:sub(1, 8) .. '/state.json') and ' as a background job' or ''
    local at = linked_at[s.id] and (' from %s; its entries before then are copies of that session'):format(show(linked_at[s.id])) or ''
    out('   continues ' .. s.continues .. job .. at)
  end
  for _, id in ipairs(s.continued_in) do
    out('   continued in ' .. id .. (files_by_id[id] and '' or ', which left no transcript' .. job_note(id)))
  end
  -- With --grep, show only each session's matches.
  if GREP then
    for _, g in ipairs(s.greps) do
      out('   ' .. g)
    end
    goto next_session
  end
  out(
    ('   typed %d  review comments %d  resent %d  sent by agents %d  compactions %d  tool errors %d'):format(
      #s.typed,
      #s.notes,
      s.resent,
      #s.agent_sent,
      s.compactions,
      s.errors
    )
  )
  if #s.unread_lists > 0 then out(('   review comment lists in another format %d, printed with --messages'):format(#s.unread_lists)) end
  if #s.compaction_times > 0 then out_list('   compacted at ', s.compaction_times) end
  if s.compacted_before then out('   last compacted before the range at ' .. s.compacted_before) end
  out_list('   skills in the range, with the first time and the number of loads: ', #names > 0 and names or { 'none' })
  if #earlier > 0 then out_list('   skills loaded only before the range: ', earlier) end
  local docs, unloaded = {}, 0
  for path, f in pairs(s.doc_files) do
    if f.unloaded > 0 then unloaded = unloaded + 1 end
    local soon = f.soon > 0 and (', %d of them within 10 minutes after a compaction, with writing read earlier in the session'):format(f.soon) or ''
    table.insert(docs, ('%s (%d edits, %d without writing%s)'):format(path, f.edits, f.unloaded, soon))
  end
  if #docs > 0 then
    table.sort(docs)
    out(('   documents edited %d, %d with edits made without writing loaded since the last compaction'):format(#docs, unloaded))
    for _, d in ipairs(docs) do
      out('     ' .. d)
    end
  end
  if s.launches > 0 then
    local soon = s.launches_soon > 0
        and (', and %d of the flagged launches came within 10 minutes after a Codex compaction, with the skill read earlier in the session'):format(
          s.launches_soon
        )
      or ''
    out(
      ('   review launches %d, %d without development-review and %d without hunk-review loaded since the last compaction%s'):format(
        s.launches,
        #s.launches_unloaded,
        #s.launches_no_guide,
        soon
      )
    )
    -- Flagged launches between the same two compactions are one lapse.
    local function stretches(set)
      local n = 0
      for _ in pairs(set) do
        n = n + 1
      end
      return (' (in %d stretch%s between compactions)'):format(n, n == 1 and '' or 'es')
    end
    if #s.launches_unloaded > 0 then out_list('     without development-review' .. stretches(s.stretches_unloaded) .. ' at ', s.launches_unloaded) end
    if #s.launches_no_guide > 0 then out_list('     without hunk-review' .. stretches(s.stretches_no_guide) .. ' at ', s.launches_no_guide) end
  end
  for _, c in ipairs(s.commands) do
    out('   cmd ' .. c)
  end
  table.sort(s.examples, function(a, b) return a.ts < b.ts end)
  local limit = opts.messages and #s.examples or math.min(#s.examples, EXAMPLES)
  for n = 1, limit do
    out('   hit ' .. s.examples[n].line)
  end
  if limit < #s.examples then out(('   (%d more hits; rerun with --messages to list them all)'):format(#s.examples - limit)) end
  if opts.messages then
    local shown
    for _, m in ipairs(s.typed) do
      if not opts.tagged or #m.tags > 0 then
        local context = opts.context or opts.tagged
        if context and m.before and m.replies ~= shown then out('   ' .. show(m.before_ts or m.ts) .. ' agent: ' .. oneline(m.before, 400)) end
        shown = m.replies
        out(('   %s %s%s'):format(show(m.ts), #m.tags > 0 and '[' .. table.concat(m.tags, ',') .. '] ' or '', oneline(m.text, 400)))
        -- The reply after one message is often the one before the next, so
        -- print each reply once.
        if opts.tagged and m.after then
          out('   ' .. show(m.after_ts or m.ts) .. ' agent after: ' .. oneline(m.after, 400))
          shown = m.replies + 1
        end
      end
    end
    for _, n in ipairs(s.notes) do
      if not opts.tagged or #n.tags > 0 then
        local tags = #n.tags > 0 and '[' .. table.concat(n.tags, ',') .. '] ' or ''
        out(('   %s %sreview comment on %s: %s'):format(show(n.ts), tags, n.file or '?', oneline(n.text, 400)))
      end
    end
    for _, l in ipairs(s.unread_lists) do
      out(('   %s review comment list in another format: %s'):format(show(l.ts), oneline(l.text, 400)))
    end
    for _, m in ipairs(s.replaced) do
      out(('   %s sent again soon after: %s'):format(show(m.ts), oneline(m.text, 200)))
    end
    for _, m in ipairs(s.agent_sent) do
      out(('   %s sent by an agent: %s'):format(show(m.ts), oneline(m.text, 200)))
    end
  end
  ::next_session::
end

out(('\nTyped messages: %d, after collapsing %d resent messages, plus %d sent by agents and not counted'):format(total.typed, total.resent, total.agent_sent))
local keys = vim.list_extend(vim.deepcopy(USER_MEASURES), { 'shell', 'editor', 'fixed_sleep', 'rex_miss' })
for _, k in ipairs(keys) do
  local n = total[k] or 0
  local rate = total.typed > 0 and n * 100 / total.typed or 0
  out(('  %-16s %4d  (%.1f per 100 typed messages)'):format(k, n, rate))
end
out(('\nReview comments the user wrote in Hunk: %d'):format(total.comments))
for _, k in ipairs(USER_MEASURES) do
  local n = total['comment ' .. k] or 0
  local rate = total.comments > 0 and n * 100 / total.comments or 0
  out(('  %-16s %4d  (%.1f per 100 review comments)'):format(k, n, rate))
end
