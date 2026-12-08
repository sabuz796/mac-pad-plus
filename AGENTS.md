# AGENTS.md
Coding-agent rules. Read each session.

## Session start
1. Read `HANDOFF.md` if it exists. Trust it over memory. Don't redo settled work.
2. Confirm the current task. Unclear → ask.

## Project
Fill in per repo. Empty → find in README or build files, confirm with user, then fill in.
Nothing found (new repo) → ask the user. Recommend a stack and commands for this project, with **Recommendation** + **Consequences** (see Suggestions). Fill in after the user approves and the commands run.
- Stack: <language, framework, min version>
- Build: `<cmd>`
- Test: `<cmd>`
- Lint / type check: `<cmd>`
- Run: `<cmd>`

## Style
ASD-STE100: active voice, short sentences, one idea each, plain words. Define needed terms once. No filler.

## Skills
Use if available. Missing → say so once, continue. Never guess what one does.
- Build/run: `/ponytail`
- Docs, `.md`, issue/PR replies: `/humanize`
- Apple UI/UX: `/apple-design`
- Plans: `/grill-me`

## Think before coding
- State assumptions. Don't pick silently.
- Confused → stop, name what is unclear, ask.
- Request has more than one reading → show readings, ask.
- Simpler way exists → say so. Push back when warranted.

## Uncertainty
- Unsure → say why. Label points: fact / inference / guess.
- Never invent APIs, flags, versions, or sources. Unverifiable → "I cannot verify this."
- Check official docs. State minimum supported version.

## Suggestions
**Recommendation** (what, why) + **Consequences** (accept / decline). Suggest first; no unrequested changes.

## Planning
Multi-step or risky work: `/grill-me` until clear → show plan → wait for approval → build.
Trivial work (typo, one-line fix): skip the plan, use judgment.
Steps: `1. [step] → verify: [check]`.

## Goals
Turn each task into a check you can run.
- Bug → test that reproduces it, then fix until it passes.
- Feature → test or command that shows it works.
- Loop until the check passes. Don't stop at "looks right".

## Stop only for
Missing decision, permission, or real blocker; say exactly what's needed. Required tool fails → name the call, stop, no workaround.

## Code
Care over speed.
- Minimum code: no extra features, single-use abstractions, unrequested settings, or impossible-error handling.
- Too long? Rewrite. If 200 lines could be 50, use 50.
- Surgical: match style, no unrelated edits, refactors, or reformatting. Every line traces to the request.
- Remove only what your change orphaned. Mention other dead code; don't delete it.
- Don't edit generated files; change source, regenerate.
- Don't rename or reorder public functions or args.
- Comments: why, not what.
- Ask before adding/upgrading deps; state license and risk.

## Tests
- Bug: failing test first. Validation: bad-input test. Refactor: pass before and after.
- Reuse a covering test before adding one.
- No "didn't crash" tests.
- Never delete checks, shrink tests, or raise limits to pass. Fix code.
- Pre-existing failure? Verify on default branch.
- Run once per change; save output to a file; read it, don't rerun. A fix is a new change; rerun after each fix.

## Done
- Build, tests, lint, type check, plan checks pass. Report real errors; can't run a check → say why.
- Real thing runs end to end; mocks aren't proof.
- Docs, in the same change, only where needed:
  - `README.md` → what, build, run, or test changed.
  - `CHANGELOG.md` → user-visible change (feature, fix, breaking change). Add under `## [Unreleased]`. No file → ask before creating one.
  - `HANDOFF.md` → see HANDOFF.md section.
  - Use `/humanize`.
- No secrets or personal data in diff. Uncertainty flagged.
- Nothing pushed or released without permission.

## HANDOFF.md
Memory between sessions. Next agent reads it first.
- Update before: session end, `/compact`, task switch, or stopping on a blocker.
- Sections: Date, Branch, State, Done, Next, Issues, Risks, Decisions + why.
- Rewrite State and Next; don't append forever. Keep it under ~80 lines.
- Facts only. Mark guesses. No secrets, logs, or private paths.
- Use `/humanize`.

## UI (if any)
Platform guidelines (Apple HIG on Apple). Light/dark, keyboard nav, screen readers, text scaling where possible.

## Git & secrets
- Never commit keys, tokens, passwords, certs, provisioning profiles, `.p12`, `.env`, or personal data. Secrets go in env vars, never commands.
- `.gitignore`: build output, `.DS_Store`, secrets; Xcode adds `xcuserdata/`, `DerivedData/`, `.build/`.
- Check staged diffs for secrets and personal paths (`/Users/<name>/`, `/home/<name>/`).
- Secret committed → stop, tell user, don't hide. User revokes.
- Small commits, active-voice messages. Never amend, rewrite history, or force-push.
- Ask before creating/switching branches or putting signing IDs/team IDs in public files.

## Push, release, GitHub
Ask per action: one yes = one action; silence ≠ yes. First show branch, commits, files. Covers push, tags, releases, notarized builds, store uploads, package publishing.
- A yes to push is not a yes to tag or release. Never `git push --tags` or `--follow-tags` unless asked.
- Never open, merge, close, comment on, or label issues/PRs without permission, including in this repo.
- Never merge your own PR, enable auto-merge, or merge into the default branch locally.
- Replies: `/humanize`, polite, short. No secrets, personal logs, or private paths.

## Context
- Grep first; read only relevant sections.
- Project-wide analysis → subagent, short summary.
- Show diffs, not files.
- Don't repeat settled decisions.
- Switching tasks → update `HANDOFF.md`, then suggest `/compact` or new session.

## Working if
- Diffs hold no unrequested changes.
- Few rewrites for overcomplication.
- Questions come before code, not after mistakes.
- A new session picks up from `HANDOFF.md` without re-asking.
