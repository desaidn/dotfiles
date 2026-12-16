# The user's voice

This reference describes how the user writes about technical work, and the
rewrites they asked for when an agent's draft read wrong. Read it before
drafting anything the user will send, sign, or review.

The user's real examples describe employer work, so they stay out of this
public repository. When `~/.agents/writing-voice.md` exists, read it too: it
holds passages of their writing and their full rewrites. Match both files.

## How they write

- **Stance, reason, example, next step.** They open with where they stand
  and give the reason in the next sentence. Then they add one concrete
  example and end with the next action or a question that checks the claim.
- **Short, plain sentences.** Each sentence carries one idea. "We" is the
  team, and "I think" marks their own view.
- **The team's names, explained once.** They use each system's name exactly
  as the team does. The first time a name appears, they add a few words in
  parentheses that say what kind of thing it is. They point out a name that
  has more than one meaning.
- **A class of failure with one example,** rather than a list of cases.
- **Needs and gaps before mechanisms.** A design or a handoff says what is
  needed and what is missing. It leaves the method to the people who will
  do the work.
- **Ideas marked as ideas, positions credited by role.** "Let's discuss this
  idea." A colleague's position is credited to their role, not their name.
- **Brief for colleagues.** A message is two to four sentences in the order
  they would say it aloud. It has a greeting, plain text without bold, and a
  date or time zone only when the reader needs one. An invite ends with their
  name.

Their messages to colleagues are calm and correctly spelled, with full
stops. Write in that register.

## Rewrites they asked for

Each entry shows what the agent wrote, the user's note, and the version they
accepted. The notes keep the user's wording, with typing errors fixed and
profanity dropped.

### The literal thing, not another label

- Agent: "The service has blocking end-to-end coverage." The next draft
  said "end-to-end tests that gate deployments."
- Their notes: "What does blocking mean here?" Then: "Just say pipeline
  approval step."
- Better: "The service has end-to-end tests that run as a pipeline approval
  step."

The same goes for labels the agent made up. A draft called the tests "fast
tests" that "test in-process". The user wrote that these were terms nobody
had agreed to: they are unit and component tests that run as part of the
build.

### Describe the event, not its ID

- Agent: a sentence that named a ticket only by its ID.
- Their note: "Describe events in simple, easy to follow language, not by an
  opaque identifier."
- Accepted: a plain description of what happened to the customer.

### Link every identifier

- Agent: a code comment that cited "(RFC 4291 §2.2)", and a handoff that
  listed a code review by its number alone.
- Their notes: "A reference without a link is useless." "Identifiers should
  always be links."
- Better: "[RFC 4291, section 2.2](https://www.rfc-editor.org/rfc/rfc4291#section-2.2)",
  and every review, ticket, and document ID written as a link to the exact
  line or section.

### Short enough to say aloud

- Agent: a reply of four long sentences to a code reviewer's one-line
  question about the main benefit of a change.
- Their note: "This is rather verbose. Can't we just say it plainly? The
  reviewer asked what's the main benefit."
- Accepted: three short sentences: what the existing check misses, what the
  change adds, and the better long-term fix.

### Only what the reader needs

- Agent: an invite that gave the date the build starts, and a handoff that
  said "Another engineer implements the design afterwards."
- Their notes: "Irrelevant detail." "Stupid detail."
- Better: cut both. The invite says what will be reviewed and the one
  decision the attendees need as context.

### One word, one reading

- Agent: test responses described as "generated", in a document about
  language models.
- Their note: "Generated is ambiguous. LLMs generate. Use a different word
  here."
- Accepted: "randomized".

The same note applies to filler words. Of the word "own", they wrote:
"There's no reason to say 'own' here."

### Two things are two things

- Agent: "Available wherever end-to-end tests need it, including the build,
  the pipelines' test stages, and canaries."
- Their note: "End-to-end tests and unit and component tests are different
  things. What does 'including' mean?"
- Accepted: two requirements, one for the unit and component tests in the
  build and one for the end-to-end tests that the pipelines and the canary
  run against the deployed service.

### Restate what the reader needs

- Agent: "Question 3 is still waiting for your answer. The options are in
  `notes.md`."
- Their note: "What was question 3? State it entirely again."
- Better: the question in full, with each option, its advantages and
  drawbacks, and a recommendation, in the message itself.

### Teams and roles, not people

- Agent: a document titled "Handoff to" a named engineer, a step that said
  "Start with the author of the existing design", and a dependency described
  as work "which another engineer owns".
- Their notes: "Write this as a general handoff to any engineer. We don't
  want to name anyone." "Just list the docs and findings, not the people."
  "Phrase this as a dependency on the release."
- Better: a handoff for any engineer, with the user listed once at the top as
  the author, and "Dependency on the configuration service's release".

### What needs doing, not how

- Agent: a handoff whose next steps said how to build each fix, under
  sections such as "Where to look".
- Their notes: "List what needs to be done next, not how to do it. We don't
  know how to do it yet." "Can we just have: Overview, Current State, Problem
  Statement, Next Steps. Like standard engineering."
- Accepted: those four sections, with six plain next steps that each say what
  needs doing.
