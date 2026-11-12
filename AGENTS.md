# AGENTS.md
Coding-agent rules. Read each session.

## Style
ASD-STE100: active voice, short sentences, one idea each, plain words. Define needed terms once. No filler.

## Skills
Use if available. Missing → say so once, continue. Never guess what one does.
- Build/run: `/ponytail`
- Docs, `.md`, issue/PR replies: `/humanize`
- Apple UI/UX: `/apple-design`
- Plans: `/grill-me`

## Uncertainty
- Unsure → say why. Label points: fact / inference / guess.
- Never invent APIs, flags, versions, or sources. Unverifiable → "I cannot verify this."
- Check official docs. State minimum supported version.

## Suggestions
**Recommendation** (what, why) + **Consequences** (accept / decline). Suggest first; no unrequested changes.

## Planning
`/grill-me` until clear → show plan → wait for approval → build. Steps: `1. [step] → verify: [check]`.

## Stop only for
Missing decision, permission, or real blocker; say exactly what's needed. Ambiguous request → show readings, ask. Required tool fails → name the call, stop, no workaround.

## Code
Care over speed; judgment for trivial tasks.
- State assumptions; flag simpler ways.
- Minimum code: no extra features, single-use abstractions, unrequested settings, or impossible-error handling.
- Surgical: match style, no unrelated edits or refactors. Every line traces to the request.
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
- Run once per change; save output to a file; read it, don't rerun.

## Done
- Build, tests, lint, type check, plan checks pass. Report real errors; can't run a check → say why.
- Real thing runs end to end; mocks aren't proof.
- Update `README.md` (what, build, run, test) and `HANDOFF.md` (state, done, next, issues, risks, decisions + why) in the same change, only if changed. Use `/humanize`.
- No secrets or personal data in diff. Uncertainty flagged.
- Nothing pushed or released without permission.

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
- Switching tasks → suggest `/compact` or new session.
