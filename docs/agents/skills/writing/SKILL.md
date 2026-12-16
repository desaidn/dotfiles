---
name: writing
description: Use when drafting or revising prose that other people will read, such as a design document, incident review, wiki page, email, chat message, status update, meeting invite, code review or pull request description, or reply to review comments, and when asked to make something read better, tighten it, or turn notes into prose.
---

# Writing

This guide turns rough input into prose a reader can follow on the first pass.
The development workflow's rules for sentences, words, and sources apply to
everything you write, and this guide does not repeat them. It adds the
standard for documents and messages written for other people. Project or user
writing guides take precedence where they are more specific. Comments and doc
comments inside code follow the `coding` skill.

## Steps

1. **Identify the medium and the reader.** A document, an email, a chat
   message, or a review description. The medium sets structure and length
   (see [Medium](#medium)). Ask if it is unclear.
2. **Do the research first.** Collect every number, name, date, and claim from
   its source, with a link. Mark anything you could not confirm instead of
   filling the gap. Do not decide options, scope, or conclusions before the
   evidence supports them.
3. **Write the takeaway.** In one or two short sentences, state what the
   reader must leave with: the decision, the ask, or the news. For a section,
   it is what that section shows. If you cannot write it, you are not ready to
   draft.
4. **Draft takeaway first, in the user's voice.** Read
   [the user's voice](references/voice.md) first. Open with the takeaway and
   put the support beneath it, in a narrative order. Apply the rules below
   while drafting, not as a later pass.
5. **Prune.** Read each sentence on its own and cut it if the reader would not
   miss it, including statements that are obvious from the context, always
   true, or no longer relevant after a revision. Deleting beats rewording.
   Keep every decision and its alternatives, each term's definition, and the
   context a first-time reader needs, even to meet a target length. Move such
   detail to an appendix or a link instead of cutting it. When a limit is
   hard, such as a form field, say what was left out and where it lives.
6. **Check every rule** below and the workflow's rules for sentences, words,
   and sources across the whole draft, then reread it as a reader who has not
   seen the conversation.
7. **Link and compare.** Search the draft for identifiers written without a
   link, such as review, ticket, commit, and document IDs. Link each one, to
   the exact line or section when there is one. Then compare the draft with
   the agent versions in
   [the rewrites the user asked for](references/voice.md#rewrites-they-asked-for)
   and in the private examples that file points to, and rewrite each
   sentence that makes the same mistake. The draft is done
   when no unlinked identifier remains and no sentence matches one.

## Rules

### Structure and narrative

- **Takeaway first.** Lead with the conclusion, then the mechanics. Before a
  table or chart, say what it shows and why it matters. Order supporting
  points strongest first. Define the problem and reach the core proposal
  quickly, because a long document loses reviewers before the main section.
- **Build a narrative.** Each statement follows from the one before. Build up
  to a proposal: what exists today, what is missing, what is proposed, then
  what the document covers. Do not assert a thesis the reader has not been led
  to.
- **Credit what exists before its limits.** Say what current work already
  does, then name the specific thing it cannot do. Prefer "the team cannot test
  this behavior end to end" over an abstract contrast such as "loose versus
  exact".
- **Introduce a framing before you use it.** If the argument rests on a model,
  such as layers of tests, explain it first, preferably using an established
  framework from the field. Describe a new component in plain words before
  giving it a name.
- **Claim, then detail.** Put each headline claim above the evidence that
  backs it. Give a list of conclusions a heading that says what they are.
- **Say it once.** Give each fact, table, or explanation one home and refer to
  it elsewhere. A classification gets one table. A later mention says only
  what is in or out of scope and links to it. Keep labels consistent with that
  table.
- **Body argues, appendix supports.** The body makes the case with the key
  evidence and a pointer to the detail. Move research, method, and large
  tables to an appendix, because readers skip big tables in the body. Never
  leave the reader to dig the argument out of the appendix.
- **Parallel items get parallel form.** Give decisions, options, and
  components the same parts in the same order, and introduce each package or
  system the same way.
- **Frame the strongest true claim, then its limits.** State the value first,
  each distinct capability on its own, then exactly what it does not do. Count
  a real benefit, such as making a test easier to write, instead of waving it
  away.

### Design documents

- **Frame the document around its decisions.** State the questions it answers
  and the decisions it asks for. Map every class of problem to what addresses
  it, and say what stays possible later.
- **Start from first principles.** Keep the current state and problem
  statement about needs and gaps, not the proposed mechanism. Evaluate the
  proposal itself against alternatives, including whether it is needed.
- **Scope with owners.** Give every in-scope and out-of-scope item an explicit
  status, one row per item. Each out-of-scope item and known gap names who or
  what catches it instead.
- **Only real alternatives.** An alternative must be distinct and feasible. A
  technique that is part of another option is not an alternative, and an
  approach that only inspired you belongs in an appendix on industry practice.
- **Right level of detail.** In a high-level design, state needs, gaps,
  boundaries, and decisions. Leave mechanisms to the low-level design, and say
  what the high-level design assumes about each deferred item. Use the level
  of effort to compare options, not as a task plan.
- **Success criteria are outcomes.** Use operational and business outcomes,
  each with a baseline and a firm target. Where telemetry is missing, use a
  justified placeholder and say what must be measured. Deliverables belong in
  next steps. Keep targets consistent with the agreed timeline.
- **Only risks this design causes.** Rate each one realistically. Frame an
  outside dependency as the release you depend on, not as the person building
  it. Ask what risks are missing.
- **Next steps in date order,** one row per team or owner, each with a date.
- **Present work already done as action taken,** and existing practice as
  precedent for the proposal.
- **Anticipate objections.** Answer the likely ones in the document. Leave out
  side remarks that hand a reviewer an objection the document does not answer
  ("customers can already do X").
- **Diagrams must earn their place.** A diagram shows exactly what it claims
  and only appears if it clarifies more than a sentence would. When you cut a
  diagram, keep the narrative it supported.

### Facts and sources

The workflow's rules for exact numbers, verification, named examples, never
inventing, and linking apply throughout. A document adds two more:

- **Use real evidence.** Build the case on problems that actually happened, not
  on work that has not shipped. When describing test coverage, say which pipelines run the
  tests and at which stage.
- **State the limits of the analysis.** Say what the evidence covers, what it
  may miss, and how it was classified.

### Standalone documents

- **No conversation state.** A document must read on its own for any engineer
  or manager. Leave out references to this conversation, earlier drafts,
  working files, draft-status lines, planning words like "for now", and who did
  what while writing it.
- **Plain document names.** Name a document for its subject, without status
  tags such as "[Final Draft]", and keep one copy.
- **Few documents.** Prefer a few clear, actionable documents over many. Keep
  the template, the running findings, and the draft separate, and do not
  propose a write-up that repeats existing documentation.
- **No editorializing.** Let the facts carry the weight. Cut dramatic lines and
  flourishes.
- **Teams and roles, not people.** Refer to the team, the role, or the
  release that a step depends on. A person appears only as the author or a
  contact, written as their `@alias`.

## Medium

- **Design documents and incident reviews.** Full sentences, following the
  rules above. In an incident review, describe the system gap and the missing
  control, not the person.
- **Email.** The subject or first line carries the ask or the news, with any
  deadline. Context follows in short paragraphs.
- **Chat message or request.** One or two sentences unless the user asks for
  more. Research before asking a broad question. Say what you are already
  doing, then ask for the specific events, references, or decision you need.
  Lead with the point. In a request, bold only the ask. A personal note is
  plain text that reads the way the user types. Use the format the user
  gives.
- **Status update or standup.** Report patterns and themes at the audience's
  level, not individual cases. Keep it short and in the user's format.
- **Meeting invite.** One or two sentences on what will be discussed, plus any
  context the attendees need. Leave out scheduling detail.
- **Handoff.** Write it for any engineer who picks up the work, with the
  sections Overview, Current State, Problem Statement, and Next Steps. Each
  next step names an outcome and leaves the method to whoever does it.
- **Code review and pull request descriptions.** Follow the workflow's
  delivery rule: Notes and Testing sections, describing the change itself.
- **Replies to review comments.** Answer where the comment was made, and only
  where a question is still open. Say what changed and where, or why it stays,
  in a sentence or two.

## Working on a draft with the user

- **Propose changes in context.** For each change, say where it is (by
  heading, not number), what the text says now, and what it would say. Only
  propose edits that add something.
- **Walk through revisions in order.** Before applying a round of edits,
  describe the changes section by section, or paragraph by paragraph when
  asked, so the user can follow the flow.
- **Keep what works.** When cutting or restructuring, keep the prose the user
  liked and confirm that no key fact was lost.
- **Recommend one option** when offering alternative wordings.
- **Check reviewer feedback against settled decisions.** Do not adopt a
  reviewer's framing, or drop a true claim, only because a reviewer disputed
  it.
- **Report status plainly:** where the draft stands, what remains, and what
  comes next. Give times in the user's time zone.
