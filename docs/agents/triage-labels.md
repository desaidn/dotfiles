# Triage labels

Triage of [GitHub issues](issue-tracker.md) uses five labels:

| Label             | Meaning                                                       |
| ----------------- | ------------------------------------------------------------- |
| `needs-triage`    | The maintainer has not evaluated the issue yet.               |
| `needs-info`      | The issue waits on its reporter for more information.         |
| `ready-for-agent` | The issue is fully specified, and an agent can work it alone. |
| `ready-for-human` | A person needs to implement the issue.                        |
| `wontfix`         | The issue will not be worked on.                              |

GitHub creates only `wontfix` by default. Create each of the other four with
`gh label create` before its first use.
