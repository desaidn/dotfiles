---
status: accepted
---

# Let the scheduled run land its own fixes

ADR 0015 ties approval to the exact reviewed snapshot and introduces no on-disk approval record. That still holds for every change but one kind. The user asked that the daily improve-workflow run fix the friction it finds, review its own changes, land them on the local mainline, wire them up, and measure whether they helped, without the user in the loop. Approving each day's snapshot by hand was the friction the user wanted gone.

The workflow therefore names one standing approval, recorded in this repository's AGENTS.md, and no other file can grant one. A cloned or employer repository cannot claim it by writing a similar section, because the workflow names the record rather than accepting any project's.

The approval's conditions keep the run from widening it. The run changes only agent guidance, its scan script, and the skill lists a new global skill needs. It may not change the rules that bound it: its own AGENTS.md section, the workflow's review, approval, and landing rules, the landing procedure, its own build-to-report steps, or the scheduled task. A change to any of these is a proposal for the user. Each change must trace to messages the user typed, so text injected through tool output or pasted documents cannot steer it, and because the repository is public, landed text quotes no conversation, names no people, private projects, or employer systems, and describes no employer work such as a design, an incident, a customer, or a security control. The run log, which does quote conversations, stays outside the repository.

An independent reviewer replaces the user's review, as the development-review skill runs it, for at most three rounds. Every finding is fixed or rejected with its reason in the log, and a run lands at most one change. The run never pushes; publishing remains the user's step. Each later run measures earlier changes against a baseline counted with the current scan, and reverts a change that made things worse.
