-- Tests for scan.lua against small synthetic Claude Code transcripts.
--
--   nvim -l .agents/skills/improve-workflow/scripts/scan_test.lua
--
-- Each case writes transcript entries under a temporary HOME, runs the scan,
-- and checks its output. The temporary folder is removed at the end.

local here = vim.fs.dirname(vim.fs.normalize(debug.getinfo(1, 'S').source:sub(2)))
local scan = vim.fs.joinpath(here, 'scan.lua')

-- The scan leaves out files under /tmp, so the fixture lives in the cache.
local root = vim.fs.joinpath(vim.fn.stdpath 'cache', 'scan-test-' .. vim.fs.basename(vim.fn.tempname()))
vim.fn.mkdir(root, 'p')
root = assert(vim.uv.fs_realpath(root))
local home, work = root .. '/home', root .. '/work'
local project = home .. '/.claude/projects/-work'
for _, dir in ipairs { project .. '/memory', work .. '/docs' } do
  vim.fn.mkdir(dir, 'p')
end
for _, file in ipairs { 'docs/notes.md', 'docs/carried.md', 'docs/kept.md', 'abs.md' } do
  vim.fn.writefile({ 'a' }, work .. '/' .. file)
end
vim.fn.writefile({ 'zsh: no matches found: *.md' }, project .. '/memory/note.md')

local count = 0
---One transcript entry as a JSON line, with a unique ID.
---@param fields table
---@return string
local function entry(fields)
  count = count + 1
  fields.uuid = 'entry-' .. count
  fields.cwd = fields.cwd or work
  return vim.json.encode(fields)
end
---@param ts string
---@param text string
---@param meta boolean? whether the harness, not the user, wrote it
local function typed(ts, text, meta) return entry { type = 'user', timestamp = ts, isMeta = meta or nil, message = { role = 'user', content = text } } end
---@param ts string
---@param id string
---@param name string
---@param input table
local function call(ts, id, name, input)
  return entry { type = 'assistant', timestamp = ts, message = { role = 'assistant', content = { { type = 'tool_use', id = id, name = name, input = input } } } }
end
---@param ts string
---@param id string
---@param text string
---@param failed boolean?
local function result(ts, id, text, failed)
  return entry {
    type = 'user',
    timestamp = ts,
    message = { role = 'user', content = { { type = 'tool_result', tool_use_id = id, content = text, is_error = failed or false } } },
  }
end
local function bash(ts, id, command) return call(ts, id, 'Bash', { command = command }) end

-- Literal JSON in the field order Hunk prints, with `noteId` first, which the
-- scan's comment parser relies on. `vim.json.encode` would order the fields
-- differently from run to run.
local comments =
  [[{"comments":[{"noteId":"user:1-1","source":"user","filePath":"docs/notes.md","body":"What does this mean?","author":"user","createdAt":"2026-12-10T10:05:00Z"}]}]]
local other_review = [[{"sessions":[{"reviewNotes":[{"noteId":"user:2-1","body":"Another review, not this one","createdAt":"2026-12-10T10:06:00Z"}]}]}]]

vim.fn.writefile({
  typed('2026-12-10T10:00:00Z', 'Update AGENTS.md with the new rule'),
  typed('2026-12-10T10:00:30Z', 'Scheduled self-improvement run. Follow the skill.', true),
  bash('2026-12-10T10:01:00Z', 't1', "cd docs && sed -i 's/a/b/' notes.md"),
  result('2026-12-10T10:01:01Z', 't1', ''),
  bash('2026-12-10T10:02:00Z', 't2', "sed -i 's/a/b/' carried.md"),
  result('2026-12-10T10:02:01Z', 't2', ''),
  bash('2026-12-10T10:03:00Z', 't3', "cd /no/such/dir && sed -i 's/a/b/' " .. work .. '/abs.md'),
  result('2026-12-10T10:03:01Z', 't3', 'cd: no such file or directory: /no/such/dir', true),
  bash('2026-12-10T10:04:00Z', 't4', "cd /no/such/dir; sed -i 's/a/b/' kept.md"),
  result('2026-12-10T10:04:01Z', 't4', 'cd: no such file or directory: /no/such/dir', true),
  call('2026-12-10T10:05:00Z', 't5', 'Read', { file_path = project .. '/memory/note.md' }),
  result('2026-12-10T10:05:01Z', 't5', 'zsh: no matches found: *.md'),
  bash('2026-12-10T10:06:00Z', 't6', 'ls *.md'),
  result('2026-12-10T10:06:01Z', 't6', 'zsh: no matches found: *.md', true),
  bash('2026-12-10T10:07:00Z', 't7', 'hunk session comment list "$sid" --type user --json'),
  result('2026-12-10T10:07:01Z', 't7', comments),
  bash('2026-12-10T10:08:00Z', 't8', 'hunk session list --json; hunk session comment list "$sid" --json'),
  result('2026-12-10T10:08:01Z', 't8', other_review .. '\n{"comments": []}'),
  bash('2026-12-10T10:09:00Z', 't9', 'hunk session comment list "$sid" --type user --json | jq -r \'.comments[].body\''),
  result('2026-12-10T10:09:01Z', 't9', 'What does this mean?'),
  bash('2026-12-10T10:10:00Z', 't10', 'hunk session comment list "$sid" --json'),
  result('2026-12-10T10:10:01Z', 't10', 'No active Hunk sessions', true),
}, project .. '/a1111111-0000-4000-8000-000000000001.jsonl')
vim.fn.writefile({
  typed('2026-12-11T09:00:00Z', 'Update AGENTS.md with the new rule.'),
}, project .. '/b2222222-0000-4000-8000-000000000002.jsonl')

---Run the scan over the test range with extra arguments.
---@param ... string
---@return string
local function run(...)
  local cmd = { 'nvim', '-l', scan, '--since', '2026-12-09T00:00', '--until', '2026-12-12T00:00', ... }
  local done = vim.system(cmd, { text = true, env = { HOME = home, TZ = 'UTC', CLAUDE_CODE_SESSION_ID = '', CODEX_THREAD_ID = '' } }):wait()
  assert(done.code == 0, 'scan failed: ' .. (done.stderr or ''))
  return done.stdout or ''
end

local failures = 0
---@param ok boolean
---@param name string
local function check(ok, name)
  if not ok then failures = failures + 1 end
  io.stdout:write((ok and 'ok - ' or 'not ok - ') .. name .. '\n')
end
local function has(text, plain) return text:find(plain, 1, true) ~= nil end

local default = run()
check(has(default, work .. '/docs/notes.md (1 edits'), 'a relative path follows the cd before it')
check(has(default, work .. '/docs/carried.md (1 edits'), 'the next call starts where the shell was left')
check(has(default, work .. '/abs.md (1 edits'), 'an absolute path stays after a failed cd')
check(has(default, work .. '/docs/kept.md (1 edits'), 'a failed cd before a semicolon leaves the shell in place')
check(not has(default, '/no/such/dir'), 'no path is resolved into a missing directory')
check(has(default, 'Typed messages: 2,'), 'a meta prompt is not a typed message')
check(default:match '\n  shell%s+1 ' ~= nil, 'a memory read is not a shell failure, a real one is')
check(has(default, 'review comments 1 '), 'only the comments list counts, not another review')
check(has(default, 'review comment lists in another format 1,'), 'a list in another format is noted, a failed one is not')
check(default:match '\nReview comments the user wrote in Hunk: 1\n  wording%s+1 ' ~= nil, 'review comments get the measures')

local repeats = run '--repeats'
check(has(repeats, '2 times in 2 sessions on 2 days'), 'a request typed in two sessions is grouped')
check(has(repeats, 'a1111111 Update AGENTS.md with the new rule'), 'a file name does not split a sentence')

vim.fn.delete(root, 'rf')
if failures > 0 then
  io.stderr:write(('%d scan test%s failed\n'):format(failures, failures == 1 and '' or 's'))
  os.exit(1)
end
io.stdout:write 'All scan tests passed.\n'
