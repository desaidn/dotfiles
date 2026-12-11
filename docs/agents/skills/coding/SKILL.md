---
name: coding
description: Use when writing or changing code in any language, including its names, structure, comments, and doc comments.
---

# Coding

This guide sets the standard for code and for the comments and documentation
inside it. The development workflow's rules still apply. Project instructions,
the project's existing conventions, and the language's idioms take precedence
where they are more specific. When one of them conflicts with this guide,
follow it and raise the conflict with the user.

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
3. **Raise tradeoffs before writing.** When a change has more than one
   reasonable design, or when the rules below pull against simplicity, the
   project's conventions, or the language's idioms, present the options and
   recommend one. Use the workflow's format for options, and raise each
   tradeoff when you find it rather than after implementing.
4. **Implement the finished form.** Write the complete change at the agreed
   design. Leave no stubs, placeholders, commented-out code, or scaffolding
   for later. If something is deliberately left out, track it where the
   project tracks work and link that item from the code.
5. **Check every rule below** across the whole change, then run the project's
   validation.

## Rules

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
- **Use the language's own tools for this style.** Examples are Java records
  and interfaces, Kotlin data classes, Rust structs and traits, TypeScript
  types and plain objects, Python dataclasses and protocols, and Lua tables
  and functions. Do not add a library that imitates another language's
  paradigm.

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
  `Result` in Rust, an `error` in Go, a `nil, message` pair in Lua, or a
  tagged union in TypeScript, Kotlin, or Java.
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
