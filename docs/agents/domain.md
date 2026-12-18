# Domain docs

This repository keeps two kinds of domain docs. [`CONTEXT.md`](../../CONTEXT.md)
is the glossary of terms that belong to this repository. [`docs/adr/`](../adr/)
holds its architecture decision records (ADRs), one file per decision. The
repository has one context, so it has one glossary and one ADR folder.

[AGENTS.md](../../AGENTS.md#domain-docs) says when to read and update these
docs. This page says how to write them.

## Glossary entries

Each entry names the term in bold, defines it, and lists the words to avoid:

```md
**Tool Tab**:
A dedicated Development Surface workspace owned by one terminal-tool instance.
_Avoid_: Terminal float, tool window
```

- **Define what the term is, not what it does,** in one or two sentences.
- **Pick one word for each concept.** List the other words people use for it
  under `_Avoid_`.
- **Include only terms that belong to this repository.** General programming
  ideas, such as timeouts or error types, stay out even when the code uses
  them often.
- **Leave out implementation details.** The glossary is not a spec or a list
  of decisions. Decisions go in ADRs.
- **Group terms under subheadings** when clear clusters form. A flat list is
  fine until then.

## When a decision gets an ADR

Offer an ADR only when a decision passes all three tests:

1. **It is hard to reverse.** Changing course later would cost real work.
2. **It would surprise a future reader.** Someone reading the code would ask
   why it was done this way.
3. **It came from a real trade-off.** There were workable alternatives, and
   the decision picked one for stated reasons.

Decisions that usually pass are the shape of the architecture, a tool choice
that would take real work to replace, a boundary on what the repository does,
a deliberate departure from the obvious approach, and a constraint the code
does not show. A decision not to do something counts too:
[ADR 0002](../adr/0002-do-not-ship-finder-opener-app.md) records why the
repository does not ship a Finder opener app. Skip the ADR when a decision is
easy to reverse, unsurprising, or had no real alternative.

## ADR format

- **File name.** `docs/adr/NNNN-short-slug.md`, numbered one above the
  highest existing number.
- **Title.** The decision as an imperative sentence, such as
  [Use flatten.nvim for editor handoff](../adr/0003-use-flatten-for-editor-handoff.md).
- **Body.** The context, the decision, and the reason. One paragraph is often
  enough. Add a section for rejected alternatives or consequences only when a
  future reader needs it.
- **Status.** Start the file with frontmatter that gives its status:

  ```md
  ---
  status: accepted
  ---
  ```

  When a later ADR replaces or changes an earlier one, set the earlier one's
  status to `superseded by ADR-NNNN` or `amended by ADR-NNNN` in the same
  change.
