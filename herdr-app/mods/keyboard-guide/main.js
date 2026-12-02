// Personal Ctrl-b command guide. The same rows drive the hints and the keys.
// Self-contained so Herdr can also load this file through a configuration link.
import { View, div } from "gpui-kit";
import { v_flex, h_flex, InputState, Input } from "gpui-base";
import { agents, spaces, panes, terminals, focused, props, closeOverlay,
  openOverlay, run, theme, hc, exec, checking, nextCommand, commands, layouts, themes, shared } from "herdr";

const directions = { h: "left", j: "down", k: "up", l: "right",
  left: "left", down: "down", up: "up", right: "right" };
const agentPanel = { width: 500, height: 320 };
const shiftedDigits = "!@#$%^&*(";
const searchPrompts = {
  commands: "Find a command…", agents: "Find an agent…",
};

// Prefer the typed character for punctuation, but retain Shift for letters.
export function keyName(e) {
  const m = e.modifiers ?? {};
  const key = e.key.toLowerCase();
  // Terminal encoders turn Ctrl-[ into Escape; native mod events do not.
  if (key === "[" && m.control && !m.alt && !m.platform && !m.shift) return "escape";
  if (m.control || m.alt || m.platform) {
    return `${m.platform ? "cmd-" : ""}${m.control ? "ctrl-" : ""}${m.alt ? "alt-" : ""}${m.shift ? "shift-" : ""}${key}`;
  }
  const typed = e.key_char;
  const i = shiftedDigits.indexOf(typed || key);
  if (i >= 0 && (typed || key).length === 1) return `shift-${i + 1}`;
  if (m.shift && /^[1-9]$/.test(key)) return `shift-${key}`;
  if (typed === "?" || key === "?" || (key === "/" && m.shift)) return "?";
  if (typed === '"' || key === '"' || (key === "'" && m.shift)) return '"';
  if (typed === ":" || key === ":" || (key === ";" && m.shift)) return ":";
  return m.shift ? `shift-${key}` : key;
}

const action = (keys, label, command, args = {}, needs = "", confirm = false) =>
  ({ keys: keys.split(" "), label, command, args, needs, confirm });
const mode = (key, label, mode) => ({ keys: [key], label, mode });
const ROOT = [
  ["MOVE", [mode("s", "Choose space →", "spaces"),
    action("h j k l", "Focus pane ← ↓ ↑ →", "direction", {}, "pane"),
    action("tab shift-tab", "Next / previous pane", "cycle", {}, "pane"),
    action("p n", "Previous / next tab", "tab-step", {}, "tab"),
    mode("a", "Choose agent →", "agents")]],
  ["PANES", [action("v", "Split vertically", "pane.split", { direction: "right" }, "pane"),
    action('- "', "Split horizontally", "pane.split", { direction: "down" }, "pane"),
    action("z", "Zoom / restore pane", "pane.zoom", {}, "pane"),
    action("x", "Close pane…", "pane.close", {}, "pane", true),
    mode("[", "Scroll & copy", "copy"),
    action("/", "Search terminal…", "terminal.search", {}, "terminal")]],
  ["TABS / SPACES", [action("c", "New tab", "tab.new"),
    action("shift-t", "Rename tab…", "tab.rename", {}, "tab"),
    action("shift-x", "Close tab…", "tab.close", {}, "tab", true),
    action("shift-n", "New space", "space.new"),
    action("shift-w", "Rename space…", "space.rename", {}, "space"),
    action("shift-d", "Close space…", "space.close", {}, "space", true)]],
  ["WORKSPACE", [action("b", "Toggle sidebar", "layout.toggle", { id: "sidebar" }),
    mode(":", "Find any command…", "commands"),
    action("shift-g", "New worktree…", "worktree", {}, "space"),
    { keys: ["q"], label: "Quit Herdr…", command: "app.quit", words: "app exit keep terminals",
      confirm: true, confirmMessage: "Terminal programs will keep running after Herdr quits." }]],
];

function guideCommandId(command, args = {}) {
  return `${command}:${JSON.stringify(Object.fromEntries(Object.entries(args).sort(([a], [b]) => a.localeCompare(b))))}`;
}

function guideCatalogue(rootGroups, snapshot) {
  const { commandInfo, layoutNames = [], themeNames = [], focus: f,
    spaces: allSpaces = [], agents: allAgents = [], panes: allPanes = [],
    terminals: allTerminals = [], layoutName = "main" } = snapshot;
  const known = new Map(commandInfo.map(c => [c.name, c]));
  // v0.1.16 advertises these but run() dispatches them as no-ops. The native
  // key handler owns them; a custom keyboard entry must not promise them.
  const unavailable = new Set(["app.hide", "app.hide_others", "app.show_all"]);
  const list = [], ids = new Set(), covered = new Set();
  const add = e => {
    if (e.command && (!known.has(e.command) || unavailable.has(e.command))) return;
    e.id ??= e.mode ? `mode:${e.mode}` : guideCommandId(e.command, e.args);
    if (ids.has(e.id)) return;
    ids.add(e.id);
    if (e.command) covered.add(e.command);
    list.push({ keys: [], args: {}, words: "", needs: "", confirm: false, ...e });
  };
  const command = (name, args, group, label, words = "", extra = {}) =>
    add({ command: name, args, group, label, words, ...extra });
  const focusNeeds = name => name.startsWith("pane.") ? "pane"
    : name.startsWith("terminal.") && name !== "terminal.open" ? "terminal"
    : ["tab.rename", "tab.close", "tab.next", "tab.prev"].includes(name) ? "tab"
    : ["space.rename", "space.close", "space.next", "space.prev"].includes(name) ? "space" : "";

  // ROOT owns shortcut labels, commands, confirmation choices and execution.
  // Only combined rows need expansion, so selecting a named direction can never
  // silently execute the first key in "h j k l" or "p n".
  for (const [group, rows] of rootGroups) for (const row of rows) {
    const base = { ...row, group, label: row.label.replace(/\s*→$/, ""), root: row };
    if (row.command === "direction") {
      for (const [key, direction] of [["h", "left"], ["j", "down"], ["k", "up"], ["l", "right"]]) {
        add({ ...base, command: "pane.go", args: { direction }, keys: [key], key,
          label: `Focus pane ${direction}` });
      }
    } else if (row.command === "tab-step") {
      for (const [key, direction] of [["p", "prev"], ["n", "next"]]) {
        add({ ...base, command: `tab.${direction}`, args: {}, keys: [key], key,
          label: `${direction === "prev" ? "Previous" : "Next"} tab` });
      }
    } else if (row.command === "cycle") {
      for (const [key, label] of [["tab", "Next pane"], ["shift-tab", "Previous pane"]]) {
        add({ ...base, command: undefined, id: `root:cycle:${key}`, key, keys: [key], label });
      }
    } else if (row.command === "worktree") {
      add({ ...base, command: undefined, id: "root:worktree:new", key: row.keys[0] });
    } else {
      add({ ...base, key: row.keys?.[0] });
    }
  }
  add({ mode: "help", group: "Guide", label: "More keys & app limits",
    words: "help keyboard shortcuts" });

  // The shipped palette's additional public actions. Prefix actions above are
  // deliberately not redefined here. Missing installed commands never appear.
  const named = [
    ["space.next", {}, "Space", "Next space", "workspace"],
    ["space.prev", {}, "Space", "Previous space", "workspace"],
    ["layout.switch", {}, "Layout", "Next layout", "look switch"],
    ["layout.reset", {}, "Layout", "Reset layout…", "default restore"],
    ["terminal.open", {}, "Terminal", "New terminal", "shell"],
    ["terminal.copy", {}, "Terminal", "Copy selection", "clipboard"],
    ["terminal.paste", {}, "Terminal", "Paste", "clipboard"],
    ["terminal.paste_image", {}, "Terminal", "Paste image", "clipboard image remote"],
    ["terminal.select_all", {}, "Terminal", "Select all terminal text", "screen scrollback"],
    ["terminal.clear_selection", {}, "Terminal", "Clear selection"],
    ["agent.next", {}, "Agent", "Next agent"], ["agent.prev", {}, "Agent", "Previous agent"],
    ["app.settings", {}, "App", "Settings…", "preferences"],
    ["app.welcome", {}, "App", "Welcome", "intro start onboarding"],
    ["app.whats_new", {}, "App", "What's new", "release news"],
    ["app.feedback", {}, "App", "Send feedback…", "report problem suggestion"],
    ["app.check_updates", {}, "App", "Check for updates", "version"],
    ["app.update", {}, "App", "Restart into the downloaded update…", "version upgrade"],
    ["app.update_core", {}, "App", "Update terminal service…", "core version upgrade"],
    ["app.reset", {}, "App", "Restore the default screen and keys…", "escape hatch broken reset"],
    ["app.zoom_in", {}, "App", "Zoom in", "bigger font"],
    ["app.zoom_out", {}, "App", "Zoom out", "smaller font"],
    ["app.zoom_reset", {}, "App", "Reset zoom", "normal font"],
    ["window.minimize", {}, "Window", "Minimize window", "keep terminals"],
    ["window.maximize", {}, "Window", "Maximize / restore window"],
    ["window.close", {}, "Window", "Close window…", "quit"],
  ];
  const confirmations = {
    "pane.close": "This ends this pane's terminal program.",
    "tab.close": "This ends every terminal program in this tab.",
    "space.close": "This ends every terminal program in this space.",
    "terminal.kill": "This ends this terminal and its sub-agents.",
    "layout.reset": "This restores the shipped layout and its clicks; Herdr keeps the old file aside.",
    "app.reset": "This sets your shown layout and keys aside and restores Herdr's defaults.",
    "app.update": "Herdr will restart into its downloaded update; terminals keep running.",
    "app.update_core": "Herdr will update its terminal service; terminals keep running.",
    "window.close": "This closes the window; on Linux it also quits Herdr. Terminals keep running.",
  };
  for (const [name, args, group, label, words] of named) {
    command(name, args, group, label, words, { needs: focusNeeds(name),
      confirm: !!confirmations[name], confirmMessage: confirmations[name] });
  }
  for (const direction of ["left", "right", "up", "down"]) {
    command("pane.swap", { direction }, "Pane", `Swap pane ${direction}`, "move reorder", { needs: "pane" });
  }
  for (const name of layoutNames) {
    const label = { main: "Herdr", terminals: "Terminals", win98: "Herdr 98" }[name] ?? name;
    command("layout.switch", { name }, "Layout", `Layout: ${label}`, `look ${name}`);
  }
  command("layout.clone", { name: layoutName }, "Layout", "Duplicate current layout", "copy customize");
  // Native mod.clone flow: a name-only prompt, no raw arguments or JSON.
  command("mod.clone", {}, "Layout", "Duplicate mod…", "copy customize", {
    dialog: { mod: "prompt", kind: "dialog", width: 380, props: {
      title: "Duplicate mod", hint: "Mod to copy; creates <name>-copy",
      command: { name: "mod.clone", args: {} },
    } },
  });
  for (const item of themeNames) {
    const name = typeof item === "string" ? item : item.name;
    command("app.theme", { name }, "App", `Theme: ${name.replace(/-/g, " ")}`, "colors look");
  }
  // Reuse the app's agent chooser; it checks agents on the active machine.
  add({ id: "dialog:new-agent", group: "Agent", label: "Start an agent…", words: "new task codex claude pi",
    dialog: { mod: "new-menu", kind: "popup", width: 250, height: 512 } });
  command("mod.open", { name: "machine-add" }, "App", "Add machine…", "remote ssh connect");
  for (const [id, label] of [["files", "Show files panel"], ["changes", "Show changes panel"]]) {
    add({ id: `panel:${id}`, group: "Layout", label, words: "sidebar project git",
      sequence: [["layout.select", { stack: "panel-body", child: id }], ["layout.show", { id: "panel" }]] });
  }
  command("layout.hide", { id: "panel" }, "Layout", "Hide side panel", "files changes");

  const space = allSpaces.find(s => s.id === f?.space);
  const tab = space?.tabs.find(t => t.id === f?.tab);
  const terminal = allTerminals.find(t => t.address === f?.terminal && t.state === "live");
  const agent = allAgents.find(a => a.address === (f?.agent || f?.terminal));
  if (tab) {
    command("tab.move", { id: tab.id, by: -1 }, "Tab", "Move tab left", "reorder");
    command("tab.move", { id: tab.id, by: 1 }, "Tab", "Move tab right", "reorder");
    command(tab.settled ? "tab.unsettle" : "tab.settle", { id: tab.id }, "Tab",
      tab.settled ? "Bring tab back" : "Put tab away; keep it running", "settle hide restore");
  }
  if (space) {
    const index = allSpaces.findIndex(s => s.id === space.id);
    const sameMachine = other => other && (other.machine ?? null) === (space.machine ?? null);
    // spaces/main.js uses global one-based positions. Stay within this
    // machine's contiguous block instead of offering a cross-machine move.
    if (sameMachine(allSpaces[index - 1])) command("space.move", { id: space.id, index }, "Space", "Move space earlier", "reorder");
    if (sameMachine(allSpaces[index + 1])) command("space.move", { id: space.id, index: index + 2 }, "Space", "Move space later", "reorder");
    add({ id: `worktree:open:${space.id}`, group: "Space", label: "Open worktree…", words: "git branch checkout",
      dialog: { mod: "worktree", kind: "dialog", width: 560, height: 480,
        props: { space: space.id, folder: f?.cwd || space.folder, action: "open" } } });
    add({ id: `worktree:remove:${space.id}`, group: "Space", label: "Remove worktree…", words: "git branch checkout delete",
      worktreeRemove: { space: space.id, folder: f?.cwd || space.folder, machine: space.machine }, needs: "space" });
  }
  if (agent) command("terminal.pin", { terminal: agent.address, pinned: !agent.pinned }, "Agent",
    `${agent.pinned ? "Unpin" : "Pin"} current agent`, "top favorite");
  if (terminal) {
    command("terminal.kill", { terminal: terminal.address }, "Terminal", "Stop current terminal…", "kill end",
      { confirm: true, confirmMessage: confirmations["terminal.kill"] });
    const parent = allTerminals.find(t => t.address === terminal.parent);
    if (parent && allPanes.some(p => p.terminal === terminal.address)) {
      command("terminal.park", { terminal: terminal.address }, "Agent", `Send back to ${parent.name || parent.address}`, "park keep running");
    }
    const toProgram = terminal.labels?.["herdr.right-click"] === "program";
    command("terminal.right_click", { terminal: terminal.address, to: toProgram ? "menu" : "program" }, "Terminal",
      toProgram ? "Use Herdr right-click menu" : "Send right-clicks to terminal program", "mouse");
    for (const [args, label] of [[{ pages: -1 }, "Scroll up a page"], [{ pages: 1 }, "Scroll down a page"],
      [{ to: "top" }, "Scroll to oldest history"], [{ to: "bottom" }, "Return to live terminal"]]) {
      command("terminal.scroll", { ...args, terminal: terminal.address }, "Terminal", label, "scrollback history");
    }
  }
  for (const a of allAgents) command("agent.focus", { terminal: a.address }, "Agent",
    `Agent: ${a.space_name} / ${a.tab_name}`, `${a.program?.name ?? ""} ${a.status} ${a.address}`);
  // Background children are absent from agents(); give them named public actions.
  for (const t of allTerminals.filter(t => t.state === "live" && t.parent && !allPanes.some(p => p.terminal === t.address))) {
    const name = t.name || t.program?.name || t.address;
    command("terminal.peek", { terminal: t.address }, "Agent", `Peek at ${name}`, `${t.address} child sub-agent`);
    command("terminal.keep", { terminal: t.address, place: "tab" }, "Agent", `Keep ${name} as a tab`, `${t.address} child sub-agent`);
  }

  // Preserve native palette forward compatibility without presenting commands
  // requiring raw identifiers, arbitrary JSON, or a meaningless empty argument.
  const hidden = new Set([
    "space.move", "tab.move", "space.select", "tab.select", "pane.focus", "pane.swap", "pane.go", "pane.split",
    "terminal.keep", "terminal.park", "terminal.kill", "terminal.peek", "terminal.show", "terminal.pin",
    "terminal.right_click", "terminal.scroll", "terminal.select", "terminal.adjust_selection", "agent.focus",
    "layout.set", "layout.toggle", "layout.show", "layout.hide", "layout.resize", "layout.select", "mod.open", "overlay.close",
    "tab.settle", "tab.unsettle", "app.palette", "app.help", "app.hide", "app.hide_others", "app.show_all",
    "app.theme", "app.settings", "app.quit", "window.close", "window.minimize", "window.maximize",
  ]);
  for (const c of commandInfo) {
    if (covered.has(c.name) || hidden.has(c.name) || c.args.some(a => a.required && a.name !== "name")) continue;
    const [noun, verb] = c.name.split(".");
    const group = noun[0].toUpperCase() + noun.slice(1);
    const label = `${verb.replace(/_/g, " ")} ${noun}`.replace(/^./, c => c.toUpperCase());
    command(c.name, {}, group, label, c.about, { needs: focusNeeds(c.name) });
  }
  return list;
}

// Call on selection, before changing modes: capture original IDs now so a
// confirmation cannot drift onto another pane, tab, or space after focus moves.
function guideCaptureEntry(entry, focus) {
  if (!entry.command || !focus) return entry;
  let args = { ...entry.args };
  if (["pane.close", "pane.zoom", "pane.split", "pane.swap"].includes(entry.command) && !args.pane) args.pane = focus.pane;
  if (["tab.close", "tab.rename"].includes(entry.command) && !args.id) args.id = focus.tab;
  if (["space.close", "space.rename"].includes(entry.command) && !args.id) args.id = focus.space;
  if (["tab.close", "space.close"].includes(entry.command) && entry.confirm) args.confirmed = true;
  return { ...entry, args };
}

export default class KeyboardGuide extends View {
  init(_props, cx) {
    this.mode = props()?.mode ?? "root";
    this.message = "";
    this.target = props()?.target ?? focused();
    this.selecting = this.mode === "copy" && !!terminals().find(t => t.address === this.target?.terminal)?.selection;
    this.copyQueue = [];
    this.copyBusy = false;
    this.copyClosed = false;
    this.copyToken = `copy-${String(props()?.overlay ?? "guide").replace(/[^a-zA-Z0-9_-]/g, "")}`;
    this.pending = null;
    this.query = "";
    this.at = 0;
    this.handle = cx.focus_handle();
    this.handle.focus();
    if (this.searching()) this.changeMode(this.mode, cx);
    if (!checking()) cx.spawn(async cx => {
      for (;;) {
        const command = await nextCommand();
        this.command(command, cx);
      }
    });
  }

  command(command, cx) {
    // run() queues requests. A command sent back through that same queue is an
    // acknowledgement: preceding selection changes are now in the live snapshot.
    if (command === `${this.copyToken}-moved` || command === `${this.copyToken}-ready`) {
      if (this.mode !== "copy" || this.copyClosed || !this.copyBusy) return;
      if (command.endsWith("-moved")) {
        const selection = terminals().find(t => t.address === this.target?.terminal)?.selection;
        if (!selection) {
          this.copyQueue = [];
          this.copyBusy = false;
          return this.hint("Selection is no longer available. Escape closes the guide.", cx);
        }
        if (!this.selecting) run("terminal.select", { terminal: this.target.terminal, at: selection.end });
        run(`keyboard-guide.${this.copyToken}-ready`);
      } else {
        this.copyBusy = false;
        this.pumpCopy(cx);
        cx.notify();
      }
      return;
    }
    if (command === "agent-preview-focus" && this.mode === "agents" && !this.copyClosed) this.input?.focus();
    else if (command === "focus") this.searching() ? this.input?.focus() : this.handle.focus();
    else if (command === "close") this.dismiss();
    else if (["root", "spaces", "agents", "copy", "help", "commands"].includes(command)) this.changeMode(command, cx);
  }

  searching() { return Object.hasOwn(searchPrompts, this.mode); }

  dismiss() {
    this.endAgentPreview();
    this.copyClosed = true;
    this.copyQueue = [];
    closeOverlay(props().overlay);
  }

  close() {
    this.endAgentPreview();
    this.copyClosed = true;
    this.copyQueue = [];
    if (this.mode === "copy" && terminals().some(t => t.address === this.target?.terminal && t.state === "live")) {
      run("terminal.clear_selection", { terminal: this.target.terminal });
    }
  }

  context() { return this.mode === "copy" ? this.target : focused(); }

  available(row) { return !row.needs || !!this.context()?.[row.needs]; }

  agentList() {
    const list = agents();
    const order = shared("keyboard.agents.order");
    if (order && order.layout === shared("layout") && Array.isArray(order.addresses)) {
      const byAddress = new Map(list.map(a => [a.address, a]));
      return order.addresses.map(address => byAddress.get(address)).filter(Boolean);
    }
    // The guide also works in layouts without the numbered sidebar.
    return [...list.filter(a => a.pinned), ...list.filter(a => !a.pinned)];
  }

  changeMode(mode, cx) {
    this.endAgentPreview();
    this.message = "";
    if ((mode === "spaces" || mode === "agents") && shared("layout") === "keyboard" && !checking()) {
      this.dismiss();
      run("layout.show", { id: "sidebar" });
      run(`keyboard-${mode}.browse`);
      return;
    }
    if (mode === "spaces") return this.hint("Choose the keyboard layout to browse the Spaces panel.", cx);
    if (mode === "agents" && !props()?.agentSwitcher && !checking()) {
      this.dismiss();
      openOverlay({ mod: "keyboard-guide", props: { mode: "agents", agentSwitcher: true },
        kind: "popup", width: 400, height: 310, at: { x: 16, y: 48 } });
      return;
    }
    if (mode === "root" && props()?.agentSwitcher) {
      this.dismiss();
      run("mod.open", { name: "keyboard-guide" });
      return;
    }
    if (mode === "copy") {
      const target = focused();
      if (!target?.terminal) return this.hint("Focus a terminal before entering copy mode.", cx);
      // The empty popup receives copy keys and owns native Escape/outside-click dismissal.
      this.dismiss();
      openOverlay({ mod: "keyboard-guide", props: { mode: "copy", target }, kind: "popup",
        width: 1, height: 1, at: "top", offset: 0 });
      return;
    }
    this.mode = mode;
    if (this.searching()) {
      this.query = "";
      this.at = 0;
      this.input = InputState.new({ placeholder: searchPrompts[mode] });
      this.input.on("change", (_e, cx) => { this.query = this.input.value(); this.at = 0; cx.notify(); });
      this.input.on("submit", (_e, cx) => this.chooseSearch(cx));
      this.input.focus();
    } else this.handle.focus();
    cx.notify();
  }

  searchRows() {
    let entries;
    if (this.mode === "agents") {
      entries = this.agentList().map((agent, i) => {
        const name = agent.pane_name || agent.title || agent.program?.name || agent.app;
        return {
          id: `agent-${agent.address}`, agent,
          label: [`${agent.space_name} / ${agent.tab_name}`, name].filter(Boolean).join(" · "),
          group: `${agent.status} · ${agent.address}`,
          words: [agent.program?.name, agent.app, agent.title].filter(Boolean).join(" "),
          keys: i < 9 ? [`shift-${i + 1}`] : [],
          command: "agent.focus", args: { terminal: agent.address },
        };
      });
    } else {
      entries = guideCatalogue(ROOT, { commandInfo: commands(), layoutNames: layouts(), themeNames: themes(),
        focus: this.context(), spaces: spaces(), agents: agents(), panes: panes(), terminals: terminals(),
        layoutName: shared("layout") ?? "keyboard" });
    }
    const words = this.query.toLowerCase().trim().split(/\s+/).filter(Boolean);
    return entries.filter(e => words.every(word => `${e.label} ${e.group} ${e.words ?? ""}`.toLowerCase().includes(word)));
  }

  chooseSearch(cx, entry = this.searchRows()[this.at]) {
    if (!entry) return;
    if (entry.agent) this.previewOrigin = null;
    if (entry.root) return this.runAction(entry.root, entry.key, cx);
    this.runAction(entry, entry.key, cx);
  }

  searchKey(e, cx) {
    const key = keyName(e);
    if (key === "escape" || key === "ctrl-c") {
      cx.stop_propagation();
      return this.dismiss();
    }
    if (key === "backspace" && !this.query) {
      cx.stop_propagation();
      return this.changeMode("root", cx);
    }
    const step = { up: -1, down: 1, pageup: -8, pagedown: 8, "ctrl-p": -1, "ctrl-n": 1 }[key];
    if (step) {
      cx.stop_propagation();
      this.at = Math.max(0, Math.min(this.searchRows().length - 1, this.at + step));
      return cx.notify();
    }
    // Native Input owns typing, selection, clipboard, composition and Enter.
  }

  hint(message, cx) { this.message = message; cx.notify(); }

  runAction(row, key, cx) {
    if (row.mode) return this.changeMode(row.mode, cx);
    if (!this.available(row)) return this.hint(`Focus a ${row.needs} first.`, cx);
    if (row.worktreeRemove) return this.removeWorktree(row.worktreeRemove, cx);
    if (row.sequence) {
      this.dismiss();
      for (const [command, args] of row.sequence) run(command, args);
      return;
    }
    if (row.confirm) {
      this.pending = { ...guideCaptureEntry(row, this.context()), confirm: false };
      this.mode = "confirm";
      this.handle.focus();
      return cx.notify();
    }
    if (row.dialog) {
      this.dismiss();
      openOverlay(row.dialog);
      return;
    }
    if (row.command === "direction") return this.execute("pane.go", { direction: directions[key] });
    if (row.command === "tab-step") return this.execute(key === "p" ? "tab.prev" : "tab.next");
    if (row.command === "cycle") return this.cycle(key === "shift-tab" ? -1 : 1, cx);
    if (row.command === "worktree") {
      const f = focused();
      this.dismiss();
      openOverlay({ mod: "worktree", props: { space: f.space, folder: f.cwd, action: "new" }, kind: "dialog", width: 560, height: 430 });
      return;
    }
    this.execute(row.command, row.args);
  }

  removeWorktree(target, cx) {
    if (this.worktreeChecking) return;
    this.worktreeChecking = true;
    this.hint("Checking the current checkout…", cx);
    cx.spawn(async cx => {
      try {
        const options = { cwd: target.folder, on: target.machine ?? null };
        const [gitDir, common] = await Promise.all([
          exec("git", ["rev-parse", "--absolute-git-dir"], options),
          exec("git", ["rev-parse", "--path-format=absolute", "--git-common-dir"], options),
        ]);
        if (this.copyClosed) return;
        if (gitDir.code || common.code) return this.hint("This space is not in an available Git checkout.", cx);
        const normalize = path => path.trim().replace(/\\/g, "/").replace(/\/$/, "");
        if (normalize(common.stdout) === normalize(gitDir.stdout)) {
          return this.hint("This is the main checkout. Only a linked worktree can be removed.", cx);
        }
        this.dismiss();
        openOverlay({ mod: "worktree", kind: "dialog", width: 560, height: 300,
          props: { space: target.space, folder: target.folder, action: "remove" } });
      } catch (error) {
        if (!this.copyClosed) this.hint(`Could not check this worktree: ${error}`, cx);
      } finally { this.worktreeChecking = false; }
    });
  }

  execute(command, args = {}) {
    this.dismiss();
    run(command, args);
  }

  cycle(by, cx) {
    const f = focused();
    const list = panes().filter(p => p.tab === f?.tab);
    const at = list.findIndex(p => p.pane === f?.pane);
    if (!list.length || at < 0) return this.hint("Focus a pane to cycle through this tab.", cx);
    this.execute("pane.focus", { pane: list[(at + by + list.length) % list.length].pane });
  }

  copyKey(key, cx) {
    const terminal = this.target?.terminal;
    if (key === "escape" || key === "ctrl-c" || key === "backspace") {
      if (terminal) run("terminal.clear_selection", { terminal });
      this.dismiss();
      if (key === "backspace") run("mod.open", { name: "keyboard-guide" });
      return;
    }
    if (!terminal || !terminals().some(t => t.address === terminal && t.state === "live")) {
      return this.hint("That terminal is no longer available. Escape closes the guide.", cx);
    }
    if (this.copyClosed) return;
    this.copyQueue.push(key);
    this.pumpCopy(cx);
  }

  pumpCopy(cx) {
    if (this.copyClosed || this.copyBusy || !this.copyQueue.length) return;
    const key = this.copyQueue.shift();
    const terminal = this.target?.terminal;
    if (!terminals().some(t => t.address === terminal && t.state === "live")) {
      this.copyQueue = [];
      return this.hint("That terminal is no longer available. Escape closes the guide.", cx);
    }
    const selection = terminals().find(t => t.address === terminal)?.selection;
    if (key === "y" || key === "enter") {
      if (!selection) {
        this.hint("Press v to select, then move with h j k l.", cx);
        return this.pumpCopy(cx);
      }
      run("pane.focus", { terminal });
      run("terminal.copy");
      run("terminal.clear_selection", { terminal });
      return this.dismiss();
    }
    if (key === "v" || key === "space" || key === "shift-v") {
      this.copyBusy = true;
      run("terminal.select", { terminal, at: selection?.end ?? "cursor", mode: key === "shift-v" ? "line" : "cell" });
      this.selecting = true;
      run(`keyboard-guide.${this.copyToken}-ready`);
      return this.hint("Selecting · h j k l extend · y copies · Escape cancels", cx);
    }
    const move = directions[key] ?? ({ "ctrl-u": "page_up", "ctrl-d": "page_down",
      pageup: "page_up", pagedown: "page_down", g: "home", "shift-g": "end", "0": "line_start", "shift-4": "line_end" })[key];
    if (move) {
      this.copyBusy = true;
      if (!selection) run("terminal.select", { terminal });
      run("terminal.adjust_selection", { terminal, direction: move });
      run(`keyboard-guide.${this.copyToken}-moved`);
      return cx.notify();
    }
    this.hint("h j k l move · v selects · y copies · Ctrl-u/d page · g/G top/bottom", cx);
    this.pumpCopy(cx);
  }

  key(e, cx) {
    if (this.searching()) return this.searchKey(e, cx);
    cx.stop_propagation();
    return this.dispatch(keyName(e), cx);
  }

  dispatch(key, cx) {
    if (this.mode === "copy") return this.copyKey(key, cx);
    if (key === "escape" || key === "ctrl-c") return this.dismiss();
    if (key === "ctrl-b" && this.mode === "root") {
      const terminal = focused()?.terminal;
      if (!terminal || checking()) return this.dismiss();
      // Forward only the explicitly requested literal prefix to this terminal.
      cx.spawn(async cx => {
        try {
          const result = await hc(["keys", terminal, "ctrl+b"]);
          if (result.code !== 0) throw new Error(result.stderr || "Could not send Ctrl-b");
          this.dismiss();
        } catch (error) { this.hint(String(error), cx); }
      });
      return;
    }
    if (key === "backspace") return this.changeMode("root", cx);
    if (this.mode === "confirm") {
      if (key === "y") return this.runAction(this.pending, key, cx);
      return;
    }
    if (this.mode === "help") {
      if (key === ":") return this.changeMode("commands", cx);
      return;
    }
    const digit = key.match(/^(shift-)?([1-9])$/);
    if (digit) {
      const index = Number(digit[2]);
      if (digit[1]) {
        const agent = this.agentList()[index - 1];
        if (agent) return this.execute("agent.focus", { terminal: agent.address });
        return this.hint(`No agent ${index}. The available agents are listed here.`, cx);
      }
      const tab = spaces().find(s => s.active)?.tabs.filter(t => !t.settled)[index - 1];
      if (tab) return this.execute("tab.select", { id: tab.id });
      return this.hint(`No tab ${index} in this space. Press c to create one.`, cx);
    }
    const row = ROOT.flatMap(([, rows]) => rows).find(row => row.keys.includes(key));
    if (row) return this.runAction(row, key, cx);
    const limits = { r: "Herdr app has no keyboard pane-resize command yet. Drag a divider; z toggles zoom.",
      "shift-p": "Pane renaming is not exposed by Herdr app. Shift-T renames this tab.",
      e: "Editing scrollback is not exposed by Herdr app. [ opens keyboard copy; / searches.",
      "shift-r": "Herdr app reloads personal files automatically when saved.",
      o: "Use a to choose an agent, including those waiting for you." };
    this.hint(limits[key] ?? `No command for ${key}. Choose a key shown below.`, cx);
  }

  keyLabel(key) {
    return key.replace(/^shift-/, "⇧").replace(/^ctrl-/, "Ctrl-")
      .replace("tab", "Tab").replace("escape", "Esc");
  }

  keycap(label, t, enabled = true) {
    return div().px(7).py(2).rounded(4).bg(t.chrome).border(1).border_color(t.border)
      .font_semibold().text_size(13).text_color(enabled ? t.accent : t.dim).child(label);
  }

  actionRow(id, label, shortcut, onClick, t, enabled = true) {
    return h_flex().id(id).h(32).px(8).gap(10).items_center().rounded(5).cursor_pointer()
      .hover(s => s.bg(t.hover)).on_click((_e, cx) => onClick(cx))
      .child(this.keycap(shortcut, t, enabled))
      .child(div().min_w(0).truncate().text_color(enabled ? t.foreground : t.dim).child(label));
  }

  clearPreview() {
    this.preview?.timer?.cancel();

    this.preview = null;
  }

  endAgentPreview() {
    this.clearPreview();
    const origin = this.previewOrigin;
    this.previewOrigin = null;
    if (!origin) return;
    run("space.select", { id: origin.space });
    run("tab.select", { id: origin.tab });
    if (origin.pane) run("pane.focus", { pane: origin.pane });
  }

  schedulePreview(address, cx) {
    if (this.preview?.address === address || checking()) return;
    this.clearPreview();
    if (!address) return this.endAgentPreview();
    const preview = { address };
    this.preview = preview;
    preview.timer = cx.timer.after(1000, () => {
      if (this.preview !== preview || this.searchRows()[this.at]?.agent?.address !== address) return;
      preview.timer = null;
      this.previewOrigin ??= focused();
      if (!this.previewOrigin) return;
      run("agent.focus", { terminal: address });
      run("keyboard-guide.agent-preview-focus");
    });
  }

  agentDetails(agent, t) {
    const machine = spaces().find(space => space.id === agent.space)?.machine
      || (agent.address.includes("/") ? agent.address.split("/")[0] : "This computer");
    const blocked = agent.status === "blocked";
    const fields = [["Program", agent.program?.name || agent.app], ["Machine", machine],
      ["Space", agent.space_name], ["Tab", agent.tab_name], ["Terminal", agent.address]];
    const content = v_flex().id("agent-content").flex_1().min_h(0).p(8).bg(t.background).overflow_hidden();
    content.gap(10).children(fields.filter(([, value]) => value).map(([label, value]) =>
      h_flex().gap(8).child(div().w(84).flex_none().truncate().text_color(t.muted).child(label))
        .child(div().min_w(0).truncate().child(value))));
    return v_flex().id("agent-details").relative().w(agentPanel.width).h_full().flex_none().p(16).gap(10).bg(t.chrome)
      .child(div().absolute().top(0).left(0).size(12).border_t(2).border_l(2).border_color(t.accent))
      .child(div().absolute().bottom(0).right(0).size(12).border_b(2).border_r(2).border_color(t.accent))
      .child(h_flex().items_center().gap(8)
        .child(div().flex_1().min_w(0).truncate().font_semibold().child(agent.pane_name || agent.title || agent.tab_name || agent.address))
        .child(div().flex_none().text_color(blocked ? t.blocked : t.accent).child(blocked ? "Needs input" : agent.status)))
      .child(div().truncate().text_size(12).text_color(t.muted).child([machine, agent.space_name, agent.tab_name].filter(Boolean).join(" / ")))
      .child(div().h(1).bg(t.border))
      .child(content);
  }

  render(cx) {
    if (this.mode === "copy") return div().track_focus(this.handle).size_full()
      .on_key_down((e, cx) => this.key(e, cx));
    const t = theme();
    const root = v_flex().id("keyboard-guide").track_focus(this.handle)
      .on_key_down((e, cx) => this.key(e, cx)).size_full().p(16).gap(8)
      .bg(t.background).text_color(t.foreground).text_size(14);
    const titles = { root: "Commands", agents: "Agents",
      commands: "Find a command", copy: "Scroll and copy", confirm: "Confirm action", help: "Keyboard help" };
    const controls = h_flex().items_center().gap(12);
    const control = (key, label, shortcut) => h_flex().id(`guide-${key}`).items_center().gap(5)
      .cursor_pointer().on_click((_e, cx) => this.dispatch(key, cx)).child(div().child(label))
      .child(this.keycap(shortcut, t));
    if (this.mode !== "root") controls.child(control("backspace", "Back", "⌫"));
    controls.child(control("escape", "Close", "Esc"));
    root.child(h_flex().items_center().justify_between().child(div().font_semibold().child(titles[this.mode])).child(controls));
    root.child(div().h(1).bg(t.border));
    if (this.searching()) {
      const rows = this.searchRows();
      this.at = Math.min(this.at, Math.max(0, rows.length - 1));
      const compact = !!props()?.agentSwitcher;
      const visibleRows = compact ? 5 : 9;
      const start = Math.max(0, this.at - visibleRows + 2);
      root.child(Input.new(this.input).h(34).px(10).border(1).border_color(t.accent)
        .bg(t.background).text_color(t.foreground));
      const results = v_flex().h(compact ? 156 : 277).min_w(0).flex_1().overflow_hidden().gap(2).children(rows.slice(start, start + visibleRows).map((entry, i) =>
        h_flex().id(`command-${entry.id}`).h(29).flex_none().px(8).gap(12).items_center()
          .bg(start + i === this.at ? t.selected : t.background).hover(s => s.bg(t.hover))
          .cursor_pointer().on_click((_e, cx) => this.chooseSearch(cx, entry))
          .child(div().flex_1().min_w(0).truncate().text_color(this.available(entry) ? t.foreground : t.dim).child(entry.agent ? entry.agent.pane_name || entry.agent.tab_name || entry.label : entry.label))
          .child(div().text_color(entry.agent?.status === "blocked" ? t.blocked : t.muted).text_size(12)
            .child(entry.agent ? (entry.agent.status === "blocked" ? "Needs input" : entry.agent.status) : entry.group))
          .when(!!entry.keys?.length, el => el.child(this.keycap(`Ctrl-b ${entry.keys.map(k => this.keyLabel(k)).join(" / ")}`, t))) ));
      const selectedAgent = rows[this.at]?.agent;
      this.schedulePreview(selectedAgent?.address, cx);
      root.child(h_flex().h(compact ? 156 : selectedAgent ? agentPanel.height : 277).items_start().gap(12).child(results)
        .when(Boolean(selectedAgent) && !compact, el => el.child(this.agentDetails(selectedAgent, t))));
      if (!rows.length) root.child(div().text_color(t.muted).child(`No matching ${this.mode}.`));
      root.child(div().text_color(t.muted).child(`↑ / ↓ choose · Enter runs · ${rows.length} matches`));
    } else if (this.mode === "confirm") {
      root.child(div().text_size(17).child(this.pending?.label.replace("…", "?") ?? "Confirm"));
      root.child(div().text_color(t.muted).child(this.pending?.confirmMessage ?? "This closes the selected work and its running terminal programs."));
      root.child(this.actionRow("confirm-action", "Confirm", "y", cx => this.dispatch("y", cx), t));
    } else if (this.mode === "help") {
      root.child(div().child("v / − split · Shift-1…9 choose agents · q asks to quit Herdr."));
      root.child(div().child("tmux copy flow: [ enters copy mode · v starts selection · y copies."));
      root.child(div().child("Ctrl-b Ctrl-b sends a literal Ctrl-b to your terminal."));
      root.child(div().text_color(t.muted).child("Pane resize, pane rename and edit-scrollback have no app command yet."));
      root.child(div().text_color(t.muted).child("% stays Shift-5 (agent 5). b stays the TUI sidebar toggle."));
      root.child(div().child("Clipboard and text editing keep their standard keys. Herdr commands start with Ctrl-b."));
      root.child(div().text_color(t.accent).child(":  find any command"));
    } else {
      // Keep direct shortcuts available while showing the common entry points.
      const actions = ROOT.flatMap(([, rows]) => rows);
      root.child(v_flex().gap(6).children(["s", "a", "v", "-", "c", "[", ":"].map(key => {
          const row = actions.find(row => row.keys[0] === key);
          return this.actionRow(`action-${key}`, row.label, this.keyLabel(key),
            cx => this.runAction(row, key, cx), t, this.available(row));
        })));
    }
    if (this.message) root.child(div().text_color(t.accent).child(this.message));
    return root;
  }
}
