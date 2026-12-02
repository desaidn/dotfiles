// Exercise the actual badge renderers and prefix handler against the same model.
// This is a behavior fixture for Herdr's native JavaScript mods, not a UI driver.
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const mods = process.argv[2];
let scene;

// Keep children, IDs, and callbacks; presentation-only builder methods are inert.
// In particular, .when() must behave like GPUI or hidden badges could pass tests.
function element(kind) {
  const node = { kind, nodeId: null, nodes: [], events: {}, attributes: {} };
  let builder;
  builder = new Proxy(node, { get(target, key) {
    if (key in target) return target[key];
    if (key === 'id') return value => { node.nodeId = value; return builder; };
    if (key === 'child') return child => {
      assert.notEqual(child, null, 'GPUI .child() does not accept null');
      assert.notEqual(child, undefined, 'GPUI .child() does not accept undefined');
      node.nodes.push(child);
      return builder;
    };
    if (key === 'children') return children => { node.nodes.push(...children.filter(child => child != null)); return builder; };
    if (key === 'when') return (condition, fn) => condition ? fn(builder) : builder;
    if (key.startsWith('on_')) return (...args) => { node.events[key] = args.at(-1); return builder; };
    return (...args) => { node.attributes[key] = args; return builder; };
  } });
  return builder;
}

const cx = {
  notify() {}, stop_propagation() {}, timer: { every() {} },
  focus_handle: () => ({
    focus() { assert.ok(!this.released); scene.keyboard = this; },
    is_focused() { return scene.keyboard === this; },
    release() { this.released = true; if (this.is_focused()) scene.terminalHandle.focus(); },
  }),
  spawn(task) { assert.ok(scene.live, 'Unexpected background task'); return task(cx); },
};
const api = {
  View: class {},
  ...Object.fromEntries(['div', 'v_flex', 'h_flex', 'svg', 'image'].map(kind => [kind, () => element(kind)])),
  InputState: { new: () => ({ on() {}, focus() {} }) }, Input: { new: () => element('input') },
  ScrollHandle: { new: () => ({ scroll_to_item() {} }) },
  agents: () => scene.agents, terminals: () => scene.terminals, panes: () => scene.panes,
  spaces: () => scene.spaces, machines: () => [], hc: async () => ({ code: 0, stdout: '{"machines":[]}' }),
  focused: () => scene.focus, props: () => scene.props,
  theme: () => ({ background: '#0e0e0e', foreground: '#ffffff', accent: '#8abeb7' }),
  window: () => ({ platform: 'macos' }), settings: () => ({ zoom: 1 }),
  layout: () => ({ children: [{ id: 'sidebar', size: { px: scene.sidebarWidth } }] }),
  shared: key => scene.shared[key], setShared: (key, value) => {
    scene.publications.push([key, JSON.parse(JSON.stringify(value))]);
    if (!scene.deferShared) scene.shared[key] = value;
  },
  setAgentOrder: order => { scene.displayOrder = Array.from(order); },
  run: (command, args = {}) => scene.calls.push([command, JSON.parse(JSON.stringify(args))]),
  openOverlay() {}, closeOverlay() { scene.closed++; scene.terminalHandle?.focus(); },
  checking: () => !scene.live,
  nextCommand: () => new Promise(resolve => { scene.deliver = resolve; }),
  localStorage: {
    getItem: key => scene.storage.get(key) ?? null,
    setItem: (key, value) => scene.storage.set(key, value),
    removeItem: key => scene.storage.delete(key),
  },
};

function load(name, className) {
  const filename = path.join(mods, name, 'main.js');
  const source = fs.readFileSync(filename, 'utf8')
    .replace(/^import[\s\S]*?from "[^"]+";\n/gm, '')
    .replace(/^export function /gm, 'function ')
    .replace(`export default class ${className}`, `class ${className}`);
  const context = vm.createContext({ ...api });
  vm.runInContext(`${source}\nglobalThis.Mod = ${className};`, context, { filename });
  return context.Mod;
}
const Tabs = load('keyboard-tabs', 'Tabs');
const Spaces = load('keyboard-spaces', 'Spaces');
const Agents = load('keyboard-agents', 'Agents');
const KeyboardGuide = load('keyboard-guide', 'KeyboardGuide');

function fresh() {
  scene = {
    agents: [], terminals: [], panes: [], calls: [], publications: [], closed: 0, storage: new Map(),
    sidebarWidth: 268, shared: { layout: 'keyboard', 'agents.sort': 'priority' }, props: { overlay: 'test' },
    focus: { space: 's1', tab: 't1', pane: 'p1', terminal: 'term1' },
    spaces: [{ id: 's1', name: 'One', active: true, tabs: [] }, { id: 's2', name: 'Two', tabs: [] }],
  };
}
function view(Class) { const instance = new Class(); instance.init({}, cx); return instance; }
function walk(tree) {
  if (typeof tree !== 'object' || !tree) return [];
  return [tree, ...tree.nodes.flatMap(walk)];
}
function containingRow(tree, badge, kind, parent = null) {
  if (typeof tree !== 'object' || !tree) return null;
  const rowPrefix = kind === 'tab' ? /^tab-(?!key-|scroll$)/ : /^(ag-|sub-)/;
  const row = rowPrefix.test(tree.nodeId ?? '') ? tree : parent;
  if (tree === badge) return row;
  for (const child of tree.nodes) {
    const found = containingRow(child, badge, kind, row);
    if (found) return found;
  }
  return null;
}
function find(tree, id) {
  const node = walk(tree).find(node => node.nodeId === id);
  assert.ok(node, `Expected rendered ${id}`);
  return node;
}
function text(tree) {
  return typeof tree === 'object' && tree ? tree.nodes.map(text).join('') : String(tree);
}
function outlineVisible(tree, panel) {
  const layer = find(tree, `${panel}-focus`), ring = find(layer, `${panel}-focus-ring`);
  const style = element('focus-style');
  if (layer.attributes.track_focus?.[0].is_focused()) layer.attributes.focus[0](style);
  return (style.attributes.opacity ?? layer.attributes.opacity)[0] * ring.attributes.opacity[0] > 0;
}
function press(guide, key, shift = false) {
  guide.key({ key, keystroke: key, modifiers: { shift } }, cx);
}
function dispatch(number, agent, chooser = false) {
  const guide = view(KeyboardGuide);
  scene.calls = [];
  if (chooser) {
    press(guide, 'a');
    for (let i = 1; i < number; i++) press(guide, 'down');
    guide.chooseSearch(cx);
  } else press(guide, String(number), agent);
  assert.equal(scene.calls.length, 1, `Badge ${number} should dispatch exactly once`);
  return scene.calls[0];
}
function badges(tree, prefix) {
  return walk(tree).filter(node => node.nodeId?.startsWith(prefix));
}
function checkBadges(tree, kind, expected) {
  const agent = kind === 'agent', prefix = `${kind}-key-`;
  const rendered = badges(tree, prefix);
  if (agent) assert.deepEqual(rendered.map(text), rendered.map((_, i) => `⇧${i + 1}`),
    'Agent badges must increase consecutively in actual rendered row order');
  const actual = {};
  for (const badge of rendered) {
    const target = badge.nodeId.slice(prefix.length);
    const row = containingRow(tree, badge, kind);
    assert.equal(row?.nodeId.replace(kind === 'tab' ? /^tab-/ : /^(ag-|sub-)/, ''), target,
      'Badge must be inside the row for the terminal or tab it advertises');
    const number = text(badge);
    actual[target] = number;
    assert.match(number, agent ? /^⇧[1-9]$/ : /^[1-9]$/, 'Badge must name a supported key');
    const digit = Number(number.replace('⇧', ''));
    assert.deepEqual(dispatch(digit, agent), agent
      ? ['agent.focus', { terminal: target }] : ['tab.select', { id: target }],
    `Visible ${number} must focus the row carrying that badge`);
    if (agent) assert.deepEqual(dispatch(digit, true, true), ['agent.focus', { terminal: target }],
      `Agent picker row ${digit} must agree with the sidebar`);
  }
  assert.deepEqual(actual, expected, 'Visible badge coverage and values');
}
function addAgent(address, status, space = 's1', extras = {}) {
  const tab = `tab-${address}`;
  const agent = { address, status, space, space_name: space === 's1' ? 'One' : 'Two',
    tab, tab_name: address, pane: `pane-${address}`, seq: scene.agents.length,
    program: { agent: true, name: 'Codex', key: 'codex' }, ...extras };
  scene.agents.push(agent);
  scene.spaces.find(s => s.id === space).tabs.push({ id: tab, name: address, named: true });
  scene.panes.push({ ...agent, terminal: address });
  scene.terminals.push({ ...agent, state: 'live' });
  return agent;
}
function switchSort(sidebar, sort) {
  scene.props = { sortMenu: true, overlay: 'sort' };
  find(sidebar.render(cx), `sort-${sort}`).events.on_click({}, cx);
  scene.props = { overlay: 'test' };
  return sidebar.render(cx);
}

let count = 0;
function test(name, fn) { fresh(); fn(); console.log(`ok ${++count} - ${name}`); }

test('Sidebar browsing wraps and Escape restores the original pane', () => {
  const sidebar = view(Agents);
  sidebar.origin = scene.focus;
  sidebar.order = ['one', 'two']; sidebar.rowAddresses = ['one', 'two']; sidebar.current = 'one';
  sidebar.browseKey({ key: 'up' }, cx);
  assert.equal(sidebar.current, 'two');
  sidebar.browseKey({ key: 'j' }, cx);
  assert.equal(sidebar.current, 'one');
  sidebar.browseKey({ key: 'escape' }, cx);
  assert.equal(sidebar.origin, null);
  assert.deepEqual(scene.calls.at(-1), ['pane.focus', { pane: 'p1' }]);
});

test('Tab badges and digit dispatch follow live tabs through reorder and settlement', () => {
  scene.spaces[0].tabs = [
    { id: 'old', name: 'Old', settled: true }, { id: 't1', name: 'Editor', active: true },
    { id: 't2', name: 'Build' }, { id: 'archived', name: 'Archived', settled: true },
    { id: 't3', name: 'Logs' },
  ];
  const tabs = view(Tabs);
  let tree = tabs.render(cx);
  find(tree, 'tab-old'); // Still visible, but intentionally has no shortcut.
  checkBadges(tree, 'tab', { t1: '1', t2: '2', t3: '3' });
  scene.spaces[0].tabs = [scene.spaces[0].tabs[4], scene.spaces[0].tabs[1], scene.spaces[0].tabs[2]];
  scene.spaces[0].tabs[1].settled = true;
  tree = tabs.render(cx);
  checkBadges(tree, 'tab', { t3: '1', t2: '2' });
});

test('Tab badges change with the active space and stop at nine', () => {
  scene.spaces[0].tabs = [{ id: 't1', name: 'One' }];
  scene.spaces[1].tabs = Array.from({ length: 11 }, (_, i) => ({ id: `other${i + 1}`, name: `Other ${i + 1}` }));
  const tabs = view(Tabs);
  checkBadges(tabs.render(cx), 'tab', { t1: '1' });
  scene.spaces[0].active = false;
  scene.spaces[1].active = true;
  scene.focus = { ...scene.focus, space: 's2', tab: 'other1' };
  const tree = tabs.render(cx);
  find(tree, 'tab-other10');
  find(tree, 'tab-other11');
  checkBadges(tree, 'tab', { other1: '1', other2: '2', other3: '3', other4: '4', other5: '5',
    other6: '6', other7: '7', other8: '8', other9: '9' });
});

test('Agent badges, shortcuts and picker rows follow status changes in priority order', () => {
  const idle = addAgent('idle', 'idle');
  const busy = addAgent('busy', 'working');
  const blocked = addAgent('remote/blocked', 'blocked', 's2');
  const done = addAgent('done', 'done', 's2');
  const sidebar = view(Agents);
  checkBadges(sidebar.render(cx), 'agent', { 'remote/blocked': '⇧1', done: '⇧2', busy: '⇧3', idle: '⇧4' });
  assert.deepEqual(scene.displayOrder, ['remote/blocked', 'done', 'busy', 'idle']);
  idle.status = 'blocked'; busy.status = 'done'; blocked.status = 'idle'; done.status = 'working';
  checkBadges(sidebar.render(cx), 'agent', { idle: '⇧1', busy: '⇧2', done: '⇧3', 'remote/blocked': '⇧4' });
  assert.deepEqual(scene.displayOrder, ['idle', 'busy', 'done', 'remote/blocked']);
});

test('Pin changes renumber both sidebar and guide in displayed order', () => {
  const first = addAgent('first', 'blocked');
  const pin = addAgent('pin', 'idle', 's2', { pinned: true });
  addAgent('last', 'done', 's2');
  const sidebar = view(Agents);
  checkBadges(sidebar.render(cx), 'agent', { pin: '⇧1', first: '⇧2', last: '⇧3' });
  pin.pinned = false; first.pinned = true;
  checkBadges(sidebar.render(cx), 'agent', { first: '⇧1', last: '⇧2', pin: '⇧3' });
});

test('Grouping, folding and narrowing renumber only the displayed agent rows', () => {
  addAgent('one', 'idle'); addAgent('two', 'blocked'); addAgent('three', 'working', 's2');
  const sidebar = view(Agents);
  const expected = { one: '⇧1', two: '⇧2', three: '⇧3' };
  checkBadges(sidebar.render(cx), 'agent', { two: '⇧1', three: '⇧2', one: '⇧3' });
  let tree = switchSort(sidebar, 'grouped');
  assert.deepEqual(scene.displayOrder, ['one', 'two', 'three']);
  checkBadges(tree, 'agent', expected);
  find(tree, 'sp-s1').events.on_click({}, cx);
  tree = sidebar.render(cx);
  checkBadges(tree, 'agent', { three: '⇧1' });
  assert.deepEqual(scene.displayOrder, ['three']);
  find(tree, 'sp-s1').events.on_click({}, cx);
  checkBadges(sidebar.render(cx), 'agent', expected);
  scene.sidebarWidth = 76;
  checkBadges(sidebar.render(cx), 'agent', expected);
  checkBadges(switchSort(sidebar, 'priority'), 'agent', { two: '⇧1', three: '⇧2', one: '⇧3' });
});

test('Kept child badges target the child; unlisted background children have no digit', () => {
  addAgent('parent', 'idle');
  const child = addAgent('child', 'working', 's1', { parent: 'parent' });
  addAgent('peer', 'done', 's2');
  scene.terminals.push({ address: 'background', parent: 'parent', state: 'live', status: 'blocked', name: 'Worker' });
  const sidebar = view(Agents);
  let tree = sidebar.render(cx);
  const expected = { parent: '⇧1', child: '⇧2', peer: '⇧3' };
  find(find(tree, 'sub-child'), 'agent-key-child');
  assert.equal(badges(find(tree, 'sub-background'), 'agent-key-').length, 0);
  checkBadges(tree, 'agent', expected);
  find(tree, 'fold-parent').events.on_click({}, cx);
  checkBadges(sidebar.render(cx), 'agent', { parent: '⇧1', peer: '⇧2' });
  scene.sidebarWidth = 76;
  tree = sidebar.render(cx);
  find(find(tree, 'ag-child'), 'agent-key-child');
  checkBadges(tree, 'agent', { parent: '⇧1', peer: '⇧2', child: '⇧3' });
  scene.sidebarWidth = 268;
  child.pinned = true;
  checkBadges(sidebar.render(cx), 'agent', { child: '⇧1', parent: '⇧2', peer: '⇧3' });
  sidebar.folded.delete('parent');
  tree = sidebar.render(cx);
  checkBadges(tree, 'agent', { child: '⇧1', parent: '⇧2', peer: '⇧3' });
  assert.equal(badges(find(tree, 'sub-child'), 'agent-key-').length, 0,
    'A pinned child must not advertise a second badge in its parent tree');
  find(tree, 'pinned').events.on_click({}, cx);
  tree = sidebar.render(cx);
  checkBadges(tree, 'agent', expected);
  find(find(tree, 'sub-child'), 'agent-key-child');
});

test('Only the first nine displayed agents receive digits', () => {
  for (let i = 1; i <= 12; i++) addAgent(`a${i}`, i % 2 ? 'idle' : 'blocked', i <= 6 ? 's1' : 's2');
  const sidebar = view(Agents);
  const expected = { a12: '⇧1', a10: '⇧2', a8: '⇧3', a6: '⇧4', a4: '⇧5', a2: '⇧6',
    a11: '⇧7', a9: '⇧8', a7: '⇧9' };
  for (const width of [268, 76]) {
    scene.sidebarWidth = width;
    const tree = sidebar.render(cx);
    for (const address of ['a5', 'a3', 'a1']) {
      assert.equal(badges(find(tree, `ag-${address}`), 'agent-key-').length, 0);
    }
    checkBadges(tree, 'agent', expected);
  }
});

test('Grouped numbers follow changes to space and tab model order', () => {
  addAgent('one', 'idle'); addAgent('two', 'idle'); addAgent('three', 'idle', 's2');
  scene.shared['agents.sort'] = 'grouped';
  const sidebar = view(Agents);
  checkBadges(sidebar.render(cx), 'agent', { one: '⇧1', two: '⇧2', three: '⇧3' });
  scene.agents = [scene.agents[2], scene.agents[1], scene.agents[0]];
  checkBadges(sidebar.render(cx), 'agent', { three: '⇧1', two: '⇧2', one: '⇧3' });
});

test('The chooser renders the sidebar order and keeps the empty folded order', () => {
  addAgent('idle', 'idle'); addAgent('blocked', 'blocked');
  const sidebar = view(Agents);
  sidebar.render(cx);
  let guide = view(KeyboardGuide);
  press(guide, 'a');
  const rows = badges(guide.render(cx), 'command-agent-');
  assert.deepEqual(rows.map(row => row.nodeId), ['command-agent-blocked', 'command-agent-idle']);
  assert.match(text(rows[0]), /Ctrl-b ⇧1/);
  assert.match(text(rows[1]), /Ctrl-b ⇧2/);
  sidebar.folded.add('sec-4'); sidebar.folded.add('sec-1');
  checkBadges(sidebar.render(cx), 'agent', {});
  guide = view(KeyboardGuide);
  press(guide, 'a'); guide.chooseSearch(cx);
  assert.equal(scene.calls.length, 0);
  assert.match(text(guide.render(cx)), /No matching agents/);
});

test('Order publication is stable and the guide ignores stale layouts and removed agents', () => {
  addAgent('one', 'idle'); addAgent('two', 'blocked', 's2', { pinned: true });
  const sidebar = view(Agents);
  sidebar.render(cx);
  const publications = scene.publications.length;
  sidebar.render(cx);
  assert.equal(scene.publications.length, publications, 'Unchanged renders must not republish shared state');
  scene.agents = scene.agents.filter(a => a.address !== 'two');
  assert.equal(dispatch(1, true)[1].terminal, 'one', 'Removed addresses must never be dispatched');
  addAgent('three', 'working');
  scene.shared.layout = 'main';
  assert.equal(dispatch(2, true)[1].terminal, 'three', 'A different layout uses the standalone guide fallback');
  scene.shared.layout = 'keyboard';
  checkBadges(sidebar.render(cx), 'agent', { three: '⇧1', one: '⇧2' });
});

test('An open chooser follows reordering after shared snapshots are published', () => {
  const idle = addAgent('idle', 'idle');
  const blocked = addAgent('blocked', 'blocked');
  scene.deferShared = true;
  const publish = () => {
    for (const [key, value] of scene.publications.splice(0)) scene.shared[key] = value;
  };
  const sidebar = view(Agents);
  let tree = sidebar.render(cx);
  assert.equal(scene.shared['keyboard.agents.order'], undefined);
  publish();
  checkBadges(tree, 'agent', { blocked: '⇧1', idle: '⇧2' });
  const guide = view(KeyboardGuide);
  press(guide, 'a');
  idle.status = 'blocked'; blocked.status = 'idle';
  tree = sidebar.render(cx);
  publish();
  checkBadges(tree, 'agent', { idle: '⇧1', blocked: '⇧2' });
  scene.calls = [];
  guide.chooseSearch(cx);
  assert.deepEqual(scene.calls, [['agent.focus', { terminal: 'idle' }]]);
});

test('Empty tab and agent models render without phantom shortcut badges', () => {
  scene.spaces = [];
  scene.focus = null;
  checkBadges(view(Tabs).render(cx), 'tab', {});
  checkBadges(view(Agents).render(cx), 'agent', {});
});

async function checkAgentsFocus() {
  fresh();
  scene.live = true;
  const nextAgent = addAgent('other', 'working', 's2');
  scene.terminalHandle = cx.focus_handle();
  scene.terminalHandle.focus();
  const sidebar = view(Agents);
  const sendToSidebar = scene.deliver;
  const guide = view(KeyboardGuide);
  press(guide, 'a');
  assert.deepEqual(scene.calls, [['layout.show', { id: 'sidebar' }], ['keyboard-agents.browse', {}]]);
  sendToSidebar('browse');
  await new Promise(resolve => setImmediate(resolve));

  const frame = sidebar.render(cx);
  const layout = JSON.parse(fs.readFileSync(path.join(mods, '../layouts/keyboard.json'), 'utf8'));
  const work = layout.children.find(node => node.id === 'work');
  assert.deepEqual(frame.attributes.p, [work.children.find(node => node.id === 'work-body').padding]);

  // Apply the native focus style to the same cached frame even when the sidebar
  // receives neither the second prefix nor Escape and never runs render again.
  const layer = find(frame, 'agents-focus');
  const ring = find(layer, 'agents-focus-ring');
  assert.match(text(ring), /Agents   ↑ ↓/);
  assert.equal(outlineVisible(frame, 'agents'), true);
  assert.equal(scene.terminalHandle.is_focused(), false);
  scene.calls = [];
  walk(frame).find(node => node.events.on_key_down).events.on_key_down({ key: 'down' }, cx);
  assert.deepEqual(scene.calls, [['agent.focus', { terminal: 'other' }], ['keyboard-agents.browse-focus', {}]]);
  scene.focus = { space: nextAgent.space, tab: nextAgent.tab, pane: nextAgent.pane, terminal: 'other', agent: 'other' };
  scene.terminalHandle.focus();
  assert.equal(outlineVisible(frame, 'agents'), false, 'The preview pane owns the outline until the sidebar reclaims focus');
  scene.deliver('browse-focus');
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(outlineVisible(frame, 'agents'), true);
  const reopened = view(KeyboardGuide);
  assert.equal(outlineVisible(frame, 'agents'), false, 'Opening the guide must immediately release the Agents accent');
  press(reopened, 'escape');
  assert.equal(scene.terminalHandle.is_focused(), true);
  assert.equal(outlineVisible(frame, 'agents'), false, 'Only the terminal may be accented after Ctrl-b Esc');
  console.log(`ok ${++count} - Ctrl-b a and Ctrl-b Escape transfer the focus outline across a cached sidebar frame`);
}

async function checkSpacesFocus() {
  fresh();
  scene.live = true;
  scene.spaces[0].tabs.push({ id: 't1' });
  scene.panes.push({ pane: 'p1', tab: 't1' });
  scene.spaces.splice(1, 0, { id: 'remote/s1', name: 'Hidden', machine: 'remote', tabs: [] });
  scene.terminalHandle = cx.focus_handle();
  const agents = view(Agents);
  agents.origin = scene.focus;
  agents.handle.focus();
  const agentsFrame = agents.render(cx);
  const spaces = view(Spaces);
  const sendToSpaces = scene.deliver;
  spaces.folded.add('remote');
  assert.equal(outlineVisible(agentsFrame, 'agents'), true);
  const guide = view(KeyboardGuide);
  press(guide, 's');
  assert.deepEqual(scene.calls, [['layout.show', { id: 'sidebar' }], ['keyboard-spaces.browse', {}]]);
  assert.equal(scene.closed, 1);
  sendToSpaces('browse');
  await new Promise(resolve => setImmediate(resolve));
  const frame = spaces.render(cx);
  const layout = JSON.parse(fs.readFileSync(path.join(mods, '../layouts/keyboard.json'), 'utf8'));
  const sidebar = layout.children.find(node => node.id === 'sidebar');
  const lists = sidebar.children.find(node => node.id === 'sidebar-lists');
  assert.equal(lists.children.find(node => node.id === 'spaces').content.mod, 'keyboard-spaces');
  assert.deepEqual(frame.attributes.p, agentsFrame.attributes.p);
  assert.match(text(find(frame, 'spaces-focus-ring')), /Spaces   ↑ ↓/);
  const border = walk(find(frame, 'spaces-focus-ring')).find(el => el.attributes.border);
  assert.deepEqual(border.attributes.border, [1]);
  assert.deepEqual(border.attributes.rounded, [10]);
  assert.equal(outlineVisible(frame, 'spaces'), true);
  assert.equal(outlineVisible(agentsFrame, 'agents'), false);
  assert.equal(scene.terminalHandle.is_focused(), false);
  const key = walk(frame).find(node => node.events.on_key_down).events.on_key_down;
  scene.calls = [];
  for (const stroke of ['down', 'j', 'k']) key({ key: stroke }, cx);
  assert.deepEqual(scene.calls.filter(([command]) => command === 'space.select').map(([, args]) => args.id),
    ['s2', 's1', 's2'], 'Consecutive keys wrap through the visible rows before native selection is published');
  assert.deepEqual(scene.calls.at(-1), ['keyboard-spaces.browse-focus', {}]);
  scene.focus = { space: 's2' };
  scene.terminalHandle.focus();
  assert.equal(outlineVisible(frame, 'spaces'), false);
  scene.deliver('browse-focus');
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(outlineVisible(frame, 'spaces'), true);
  let nextSpacesCommand = scene.deliver;
  const reopened = view(KeyboardGuide);
  assert.equal(outlineVisible(frame, 'spaces'), false);
  press(reopened, 'escape');
  assert.equal(outlineVisible(frame, 'spaces'), false);
  assert.equal(outlineVisible(agentsFrame, 'agents'), false);
  assert.equal(scene.terminalHandle.is_focused(), true);
  console.log(`ok ${++count} - Ctrl-b s browses visible spaces and transfers the cached panel outline with focus`);

  for (const finish of ['enter', 'escape', 'backspace']) {
    scene.focus = { space: 's1', tab: 't1', pane: 'p1' };
    nextSpacesCommand('browse');
    await new Promise(resolve => setImmediate(resolve));
    nextSpacesCommand = scene.deliver;
    key({ key: 'down' }, cx);
    scene.focus = { space: 's2', pane: 'p2' };
    scene.calls = [];
    key({ key: finish }, cx);
    const restored = [['space.select', { id: 's1' }], ['tab.select', { id: 't1' }], ['pane.focus', { pane: 'p1' }]];
    if (finish === 'backspace') restored.push(['mod.open', { name: 'keyboard-guide' }]);
    assert.deepEqual(scene.calls, finish === 'enter' ? [['pane.focus', { pane: 'p2' }]] : restored);
    assert.equal(spaces.handle, null);
  }
  scene.sidebarWidth = 76;
  const rail = spaces.render(cx);
  assert.deepEqual(rail.attributes.p, frame.attributes.p);
  assert.doesNotMatch(text(find(rail, 'spaces-focus-ring')), /Spaces/);
  console.log(`ok ${++count} - Enter accepts a space, Escape restores its original pane, and Backspace returns to commands`);

  for (const removeOrigin of [false, true]) {
    scene.focus = null; // An active space can have no focused pane.
    nextSpacesCommand('browse');
    await new Promise(resolve => setImmediate(resolve));
    nextSpacesCommand = scene.deliver;
    scene.calls = [];
    key({ key: 'j' }, cx);
    assert.deepEqual(scene.calls[0], ['space.select', { id: 's2' }]);
    scene.focus = { space: 's2', pane: 'p2' };
    if (removeOrigin) scene.spaces = scene.spaces.filter(s => s.id !== 's1');
    scene.calls = [];
    key({ key: 'escape' }, cx);
    assert.deepEqual(scene.calls, removeOrigin ? [['pane.focus', { pane: 'p2' }]] : [['space.select', { id: 's1' }]]);
    nextSpacesCommand('browse-focus');
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(spaces.handle, null, 'A pending preview must not reclaim keyboard focus after Escape');
    nextSpacesCommand = scene.deliver;
  }
  console.log(`ok ${++count} - Escape restores an empty space and keeps typing in the displayed pane if the original space closed`);
}

checkAgentsFocus().then(checkSpacesFocus).then(() => console.log(`${count} rendered sidebar and numbering checks passed`)).catch(error => {
  console.error(error);
  process.exitCode = 1;
});
