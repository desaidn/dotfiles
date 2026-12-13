---
name: coding
description: Use when writing or changing code in any language, including its names, structure, comments, and doc comments.
---

# Coding

This guide sets the standard for code and for the comments and documentation
inside it. The development workflow's rules still apply.

## Steps

1. **Read the project.** Read its instructions, its glossary of domain terms,
   its decision records, and the code around the change. Find the types,
   functions, modules, and tests that already cover the concept. You are done
   when you can name the module the change belongs in and the existing code
   it will reuse.
2. **Read the documentation for everything the change calls.** For each
   library, framework, tool, and language feature, find the version the
   project pins in its manifest or lockfile. Read that version's reference
   documentation and the release notes since the version you know. Prefer
   installed sources: the package source, bundled docs, `--help`, and man
   pages, plus any dependency-source or documentation tools the machine's
   instructions provide. Note deprecations, behavior changes, and new APIs
   that replace code you would otherwise write. Do not write against an API
   from memory. You are done when every external call in the change has been
   checked against the documentation for the pinned version.
3. **Settle the judgment calls before writing.** Many rules below leave a
   choice to judgment. Examples are how far to separate the layers, whether
   to configure the strictest type checks or check only your own code, how to
   dispatch, whether to fall back to the language's usual style, which style
   to follow where the project's conventions differ, and which new names to
   introduce. List the choices this change needs and recommend an
   answer for each. Agree them with the user in one grouped request, using
   the workflow's format for options. Then implement within those answers
   without further questions. Ask again only when something you could not
   have known changes the agreed design. You are done when every choice the
   change needs has an agreed answer.
4. **Implement the finished form.** Write the complete change at the agreed
   design. Leave no stubs, placeholders, commented-out code, or scaffolding
   for later. If something is deliberately left out, track it where the
   project tracks work and link that item from the code.
5. **Check every rule below** across the whole change, then run the project's
   validation.

## Rules

### Prefer this style, and yield when it fights the language

These rules are defaults, not dogma. Apply them with judgment.

- **Project instructions come first.** Follow a project's written
  instructions wherever they set a style.
- **This guide's style comes first in every language,** including where the
  language usually does otherwise, such as raising exceptions for expected
  failures in Python and Java. Oskar Wickström's
  [Statically Typed Functional Programming with Python 3.12](https://wickstrom.tech/2024-05-23-statically-typed-functional-programming-python-312.html)
  shows the style in Python: dataclasses and unions for data, `match` to take
  them apart, and protocols for interfaces, all checked by Pyright.
- **Fall back to the language's usual style when this one gets
  complicated.** If writing code this guide's way makes it harder to read in
  a particular language, use that language's usual style instead. Agree on it
  with the user before writing any code. Either way, keep every invariant
  check.
- **Decide case by case when a project's conventions differ.** When the
  existing code follows another style, such as throwing exceptions for
  expected failures, ask the user which style the change should follow
  before implementing it.
- **Use the language's own tools for each rule.** Examples are Java records
  and sealed interfaces, Kotlin data classes and sealed classes, Rust structs,
  enums, and traits, TypeScript types and plain objects, Python dataclasses
  and protocols, and Lua tables and functions. Do not add a library that
  imitates another language's paradigm.

### Keep it simple

- **Build only what the need requires.** Add an option, layer, or abstraction
  when a real need exists, not in case one appears.
- **Give each function one job.** A call site should read as a description of
  what happens.

### Write functional, declarative code

- **Functions over data.** Model the domain as plain data, such as records,
  structs, or tables, and its operations as functions that take data and
  return new data. Prefer this to objects that bundle mutable state with
  behavior.
- **Pure by default.** A pure function's result depends only on its
  arguments, and it changes nothing outside itself.
- **Stateful code only when it is necessary.** Prefer immutable data, and
  build a new value instead of changing an existing one. When state is
  unavoidable, such as a cache, a connection, or an open file, keep it in
  infrastructure behind an interface. Keep any other mutation inside a small
  local scope.
- **Say what, not how.** Express a result with map, filter, and fold,
  comprehensions, iterators, or pipelines. Replace a long chain of
  conditionals with a table of cases. Use a loop where the language's idioms
  or performance favor it.

### Use static types

- **Write statically typed code.** Where types are optional, write them and
  run the type checker: Python type hints, LuaCATS annotations checked by the
  Lua language server, and TypeScript rather than plain JavaScript.
- **Check against the strictest settings.** Either configure the project's
  type checker at its strictest level, or check the code you write or change
  against the strictest settings and leave it clean. Settle which one in
  step 3. The [language reference](references/languages.md#strict-type-checking)
  lists the strictest settings.
- **Model the domain in types** so that invalid states cannot be built. Use a
  tagged union for "one of these cases", and a dedicated type rather than a
  bare string or number for an ID or a unit.
- **Parse at the edges.** Check outside input once, where it enters, and turn
  it into these types, so the core never checks it again. Alexis King's
  [Parse, don't validate](https://lexi-lambda.github.io/blog/2019/11/05/parse-don-t-validate/)
  explains why: a parser keeps what it learned in the type it returns.
- **No type gymnastics.** Strict checking must not cost readability. When
  satisfying the checker needs convoluted types, simplify the design. If that
  fails, use one narrow, local escape, such as a cast or an ignore comment
  that names the rule, and say why next to it.

### Separate domain, application, and infrastructure

Code falls into three layers. The names come from the layered architecture in
Eric Evans's
[domain-driven design](https://martinfowler.com/bliki/DomainDrivenDesign.html).
Alistair Cockburn's
[ports and adapters](https://alistair.cockburn.us/hexagonal-architecture/)
and Gary Bernhardt's
[functional core, imperative shell](https://www.destroyallsoftware.com/screencasts/catalog/functional-core-imperative-shell)
describe the same separation.

- **Domain** holds the problem's concepts and rules as data and pure
  functions. It performs no input or output and does not read the clock, the
  environment, or framework types.
- **Application** carries out each use case by composing domain functions
  with the infrastructure it needs. It depends on interfaces that it defines
  in its own terms.
- **Infrastructure** holds the adapters that implement those interfaces
  against the outside world: files, network, databases, processes, the clock,
  the terminal, and frameworks.
- **Dependencies point inward.** Infrastructure depends on the application and
  domain, never the reverse. Connect the concrete adapters at the entry
  point, such as `main`, a command handler, or a plugin's setup function, and
  pass them in as arguments instead of reaching for global state.
- **Scale the separation to the code.** A short script keeps the layers as
  separate functions in one file. A larger system gives each layer its own
  modules. Add a layer only when it separates something real.

### Return errors as data and throw at the edges

The Rust book's chapter
[To panic! or not to panic!](https://doc.rust-lang.org/book/ch09-03-to-panic-or-not-to-panic.html)
draws the same line between expected failures and broken invariants.

- **Return expected failures as data.** Invalid input, a missing file, or a
  rejected request is an outcome the caller must handle. Domain and
  application functions return it as a value in the language's form: a
  `Result` in Rust, an `error` in Go, a `nil, message` pair in Lua, a union
  of dataclasses in Python, or a tagged union in TypeScript, Kotlin, or Java.
- **Throw at the edges.** The entry point and the infrastructure adapters
  decide what a failure means for the program: report it, retry, exit with a
  status, or throw.
- **Always throw for a broken invariant.** A broken invariant is a bug, such
  as a state the code should never reach or a violated precondition. Fail at
  once with an assertion, panic, or exception, wherever it is detected, and
  never return it as data.

### Prefer interfaces and composition

- **Define an interface by what the caller needs,** in the caller's terms,
  and keep it small.
- **Compose behavior** from functions and small modules instead of
  inheritance.
- **Place interfaces at real boundaries.** Put one wherever the application
  reaches infrastructure, so a test can supply a fake. Elsewhere, add one
  only when a second implementation exists.
- **Dispatch dynamically where the set of implementations is open.** When new
  implementations can appear, such as adapters at a seam, test fakes, or
  plugins, call them through an interface, trait object, or function value
  chosen at run time.
- **Match exhaustively where the set of cases is closed.** When the domain
  owns a fixed set of cases, such as a request that is pending, accepted, or
  rejected, model it as a tagged union. Handle it with an exhaustive `match`,
  `switch`, or `when`, so the compiler lists every place to update when a
  case is added. Java's
  [sealed classes](https://openjdk.org/jeps/409) and
  [pattern matching for `switch`](https://openjdk.org/jeps/441), Kotlin's
  [sealed classes](https://kotlinlang.org/docs/sealed-classes.html#use-sealed-classes-with-when-expression),
  and Rust's enums support this.
- **Follow the language's dispatch idiom.** For example, Rust prefers
  generics, which the compiler resolves ahead of time, and uses `dyn Trait`
  when values of different types must live together. The Rust book's chapter
  on [trait objects](https://doc.rust-lang.org/book/ch18-02-trait-objects.html)
  explains the tradeoff.

### Maintain the codebase ontology

The codebase ontology is the set of names the user and agents agree on for
the project's concepts, together with where each concept lives in the code.
Domain-driven design calls the naming part a
[ubiquitous language](https://martinfowler.com/bliki/UbiquitousLanguage.html).

- **Use the glossary's names everywhere:** in types, functions, modules,
  files, tests, and comments. Name the concept, not the mechanism.
- **One name per concept, one concept per name.** Do not add a synonym for an
  existing concept, and do not reuse a name for something different.
- **Propose new terms before using them.** Define each term for the user and,
  once agreed, record it in the project's glossary. If the project has no
  glossary, ask where it should live.
- **Raise disagreements.** When the code and the glossary disagree, say so
  rather than silently picking one.
- **Follow the language's naming conventions** for case and form.

### Organize for reuse

- **Put code where the ontology says the concept lives.** Follow the
  project's layout. In new code, group by domain concept first and by layer
  within it, so one concept's code sits in one place.
- **Search before writing.** Reuse or extend an existing function, type, or
  helper instead of writing a near-copy. When you find duplicates, merge them
  if that is within scope, and otherwise mention them.
- **Share code that changes for the same reason.** Two pieces of code that
  look alike but serve different concepts stay separate.

### Comment the non-obvious

- **Follow the language's conventions** for comments and doc comments: the
  doc-comment form, its link syntax, and its documentation tool. The
  [language reference](references/languages.md) lists them for the common
  languages.
- **Explain what the code cannot show.** That includes why it is written this
  way, rules that must always hold, units and ranges, ordering and
  concurrency constraints, error behavior, performance limits, a workaround
  and the bug behind it, and an obvious approach that was tried and failed.
  Do not restate what names, types, and code already say.
- **Document each public interface's contract:** what the caller provides,
  what it gets back, and what can fail. Add implementation comments only
  where the code needs them.
- **Keep comments clear, concise, and to the point.** The workflow's rules for
  sentences, words, and sources apply to comments. Load `writing` for a
  README, design note, or other standalone document.
- **Describe the code as it is.** Leave out how it changed, who asked, and
  what the conversation decided. Commit messages and reviews hold that
  history.
- **Update or delete comments the change makes wrong.** In the words of
  [PEP 8](https://peps.python.org/pep-0008/#comments), comments that
  contradict the code are worse than no comments.

### Leave durable links

Link the source behind each non-obvious decision, so that another person or
agent can check it later.

- **Code in the project:** name it by path and symbol, using the language's
  link syntax so the documentation tool can check it. Never cite a line
  number, because lines move.
- **External documentation:** link the page for the version in use, with an
  anchor to the section.
- **Code in another repository:** use a permanent link at a commit or tag,
  not a branch. On GitHub, pressing
  [`y`](https://docs.github.com/en/repositories/working-with-files/using-files/getting-permanent-links-to-files)
  on a file turns its URL into one.
- **Decisions and tracked work:** cite the issue, ticket, or decision record
  by its ID, with a link.
- **Avoid links that rot or need private context,** such as chat threads,
  paths outside the repository, temporary files, and search results.
