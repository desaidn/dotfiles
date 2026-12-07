---
name: writing
description: Use when drafting or revising prose that other people will read, such as a design document, incident review, wiki page, email, chat message, code review or pull request description, or reply to review comments, and when asked to make something read better, tighten it, or turn notes into prose.
---

# Writing

This guide turns rough input into prose a reader can follow on the first pass.
The development workflow's communication rules still apply; this guide adds the
standard for anything written for other people. Project or user writing
guides take precedence where they are more specific.

## Steps

1. **Identify the medium and the reader.** A document, an email, a chat
   message, or a review description. The medium sets structure and length
   (see [Medium](#medium)). Ask if it is unclear.
2. **Write the takeaway.** In one or two short sentences, state what the
   reader must leave with: the decision, the ask, or the news. For a section,
   it is what that section shows. If you cannot write it, you are not ready to
   draft.
3. **Gather the facts.** Collect every number, name, date, and claim from its
   source, with a link. Mark anything you could not confirm instead of filling
   the gap.
4. **Draft takeaway first.** Open with the takeaway and put the support
   beneath it. Apply the rules below while drafting, not as a later pass.
5. **Prune.** Read each sentence on its own and cut it if the reader would not
   miss it. Deleting beats rewording.
6. **Check every rule** below across the whole draft, then reread it as a
   reader who has not seen the conversation.
7. **Show the changes.** When revising, describe what changed under each
   heading, in the document's own order, so the user can follow the flow
   before approving.

## Rules

### Structure

- **Takeaway first.** Lead with the conclusion, then the mechanics. Before a
  table or chart, say what it shows and why it matters. Order supporting
  points strongest first.
- **Claim, then detail.** Put each headline claim above the evidence that
  backs it. Do not interleave the two.
- **Say it once.** Give each fact, table, or explanation one home and refer to
  it elsewhere. Three tables covering the same cases should be one table.
- **Body argues, appendix supports.** The body makes the case with the key
  evidence and a pointer to the detail. Move research and long evidence to an
  appendix, but never leave the reader to dig the argument out of it.
- **Frame the strongest true claim, then its limits.** State the value first,
  then exactly what it does not do. Do not undercut a benefit with a vague
  aside ("it makes these easier, but isn't what catches them") when the
  benefit is real.

### Sentences

- **Short, complete sentences.** Aim for under 25 words. Split a long sentence
  instead of chaining clauses with commas or semicolons. No run-ons.
- **Active voice.** Name who does what: "the team removed the entry", not "the
  entry was removed".
- **No em dashes.** Use a comma, colon, or period.
- **Say it directly.** Cut filler ("in order to", "it is worth noting",
  "basically") and hedges the facts do not need. Replace roundabout phrasing
  with the plain version: "turned on only by a setting that code inside the
  sandbox can't change", not "a switch the sandbox can't forge".
- **No clipped shorthand.** Do not write sentences that compress a finding
  into a count and a label ("17 needed what only the endpoint gives"). Say
  what the count is and what it means.

### Words

- **Use the agreed names.** Call things what the user, the team, and the
  systems call them: package, service, and feature names as they appear in
  the source. Do not coin categories, labels, or phrases ("fast tests",
  "kind F", "experiment 1") that nobody agreed to. If a new term is truly
  needed, propose it to the user first and define it on first use.
- **Plain words over jargon.** Leave out implementation detail the reader does
  not need. Define an essential unfamiliar term once.
- **Avoid words that mislead in context.** For example, "generated" next to a
  language model suggests the model produced it; "blocking", "neutral", or
  "for now" can each mean several things. Pick the word that has one reading.
- **Use the field's terms correctly.** When a document type has established
  vocabulary, such as one-way and two-way door decisions or requirement
  levels, use it the way that field does.

### Facts

- **Exact and in context.** Give the number, its total, its time range, and
  what it counts: "16 of the 20 customer-reported defects from January to
  June", not "most defects". Do not write "about" for something you can count.
  When you report part of a set, account for the rest.
- **Verify before you write.** Check every claim against code, tickets,
  documents, or command output, and link the source. When the user doubts a
  claim, recheck the source instead of defending the wording.
- **Never invent.** Do not add facts, examples, test types, or scope that the
  sources do not contain. If something is missing, leave a visible marker or
  ask.
- **Link what you name.** Link packages, files, code, tickets, and documents
  when you mention them. If the format cannot combine code styling and a link,
  keep the link.

### Standalone documents

- **No conversation state.** A document must read on its own for any engineer
  or manager. Leave out references to this conversation, earlier drafts,
  local files, working notes, planning words like "for now", and who did what
  while writing it.
- **Right level of detail.** In a high-level design, state needs, gaps, and
  decisions; leave implementation detail to the low-level design. Use the
  level of effort to compare options, not as a task plan.
- **Do not invite the wrong argument.** Leave out side remarks that hand a
  reviewer an easy objection ("customers can already do X") unless the
  document answers it.
- **No editorializing.** Let the facts carry the weight. Cut dramatic lines and
  flourishes.

## Medium

- **Design documents and incident reviews.** Full sentences. Each section
  leads with its takeaway. Label decisions consistently. In an incident
  review, describe the system gap and the missing control, not the person.
- **Email.** The subject or first line carries the ask or the news, with any
  deadline. Context follows in short paragraphs.
- **Chat message.** One or two sentences unless the user asks for more. Lead
  with the specific question or point, and ask for specific examples rather
  than general opinions. Use the format the user gives.
- **Code review and pull request descriptions.** Follow the workflow's
  delivery rule: Notes and Testing sections, describing the change itself.
- **Replies to review comments.** Answer the comment where it was made. Say
  what changed and where, or why it stays, in a sentence or two.
