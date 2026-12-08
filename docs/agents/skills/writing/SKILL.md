---
name: writing
description: Use when drafting or revising prose that other people will read, such as a design document, incident review, wiki page, email, chat message, status update, meeting invite, code review or pull request description, or reply to review comments, and when asked to make something read better, tighten it, or turn notes into prose.
---

# Writing

This guide turns rough input into prose a reader can follow on the first pass.
The development workflow's communication rules still apply. This guide adds the
standard for anything written for other people. Project or user writing
guides take precedence where they are more specific.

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
4. **Draft takeaway first, in a narrative order.** Open with the takeaway and
   put the support beneath it. Apply the rules below while drafting, not as a
   later pass.
5. **Prune.** Read each sentence on its own and cut it if the reader would not
   miss it, including statements that are obvious from the context, always
   true, or no longer relevant after a revision. Deleting beats rewording.
6. **Check every rule** below across the whole draft, then reread it as a
   reader who has not seen the conversation.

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

### Sentences

- **Short, complete sentences.** Aim for under 25 words. Split a long sentence
  instead of chaining clauses with commas or semicolons. No run-ons.
- **Active voice.** Name who does what: "the team removed the entry", not "the
  entry was removed".
- **No em dashes.** Use a comma, colon, or period.
- **Say it directly.** Cut filler ("in order to", "it is worth noting",
  "basically") and hedges the facts do not need. Replace roundabout or
  metaphorical phrasing with the literal statement: "turned on only by a
  setting that code inside the sandbox can't change", not "a switch the sandbox
  can't forge". When a phrase is rejected, rewrite the sentence from scratch.
- **No clipped shorthand.** Do not compress a finding into a count and a label
  ("17 needed what only the endpoint gives"). Say what the count is and what it
  means.

### Words

- **Use the agreed names.** Call things what the user, the team, and the
  systems call them: package, service, and feature names as they appear in
  the source. Do not coin categories, labels, or phrases ("fast tests",
  "in-process", "kind F", "experiment 1") that nobody agreed to. If a new term
  is truly needed, propose it to the user first and define it on first use.
- **Plain words over jargon.** Leave out implementation detail the reader does
  not need. Define an essential unfamiliar term once, and say what kind of
  thing a name refers to: a service, a package, a stack, a test suite.
- **Describe behavior, not identifiers.** Say what happened in plain language
  rather than naming files, flags, or hashes. When an item has a natural ID,
  such as a ticket number, use that.
- **Pin down terms with more than one meaning.** When a word can name several
  things, such as a product and its code, say which part you mean. Do not join
  distinct things with "including", and do not let wording imply a false split.
- **Avoid words that mislead in context.** For example, "generated" next to a
  language model suggests the model produced it. Words such as "blocking",
  "neutral", or "for now" can each mean several things. Pick the word that has one reading.
- **Use the field's terms correctly.** Prefer the standard term over an
  invented one ("regressions", not "escaped defects"). When a document type has
  established vocabulary, such as one-way and two-way door decisions or
  functional and non-functional requirements, use it the way that field does.

### Facts and sources

- **Exact and in context.** Give the number, its total, its time range, and
  what it counts: "16 of the 20 customer-reported defects from January to
  June", not "most defects". Do not write "about" for something you can count.
  When you report part of a set, account for the rest.
- **Verify before you write.** Check every claim against code, tests,
  pipelines, tickets, or documents, and link the source. When the user doubts a
  claim, recheck the source instead of defending the wording. When sources
  disagree, resolve it against the primary source and say so.
- **Use real evidence.** Build the case on problems that actually happened, not
  on work that has not shipped. When describing test coverage, say which pipelines run the
  tests and at which stage.
- **State the limits of the analysis.** Say what the evidence covers, what it
  may miss, and how it was classified.
- **Back general claims with named examples.** A phrase such as "as common
  tools do" needs the tools named and their documentation linked. Weight
  outside examples fairly, so that no one source dominates.
- **Never invent.** Do not add facts, examples, test types, restrictions, or
  scope that the sources do not contain. If something is missing, leave a
  visible marker or ask. Mark the user's speculative ideas as ideas, not
  findings.
- **Link what you name.** Link packages, files, code, tickets, documents, API
  references, and every section you refer to, with link text that says what the
  source is. Chat threads are not citations: cite the ticket, review, or
  document behind them. If the format cannot combine code styling and a link,
  keep the link.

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

## Medium

- **Design documents and incident reviews.** Full sentences, following the
  rules above. In an incident review, describe the system gap and the missing
  control, not the person.
- **Email.** The subject or first line carries the ask or the news, with any
  deadline. Context follows in short paragraphs.
- **Chat message or request.** One or two sentences unless the user asks for
  more. Research before asking a broad question. Say what you are already
  doing, then ask for the specific events, references, or decision you need.
  Lead with the point and bold the ask or the key claim. Use the format the
  user gives.
- **Status update or standup.** Report patterns and themes at the audience's
  level, not individual cases. Keep it short and in the user's format.
- **Meeting invite.** One or two sentences on what will be discussed, plus any
  context the attendees need. Leave out scheduling detail.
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
