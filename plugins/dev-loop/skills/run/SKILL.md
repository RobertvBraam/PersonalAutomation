---
name: run
description: >-
  Run one Dev Loop: take a human's Rework on one of the Owner's PRs first,
  otherwise Claim the oldest Issue in the Queue (open, labelled
  ready-for-agent, bugs first), route it to the Designer or Architect when it
  needs a Brief, then run Iterations of the developer agent against the
  reviewer agent until the reviewer approves the head commit. Ends with a
  green PR, merged by the loop when the Autonomy Level allows it, or with a
  Hand-off a later run can resume from. Use when invoked as /dev-loop:run,
  optionally with an Issue number, in a repository with a
  docs/agents/dev-loop.md profile.
model: opus
effort: xhigh
---

# Dev loop

One run ships **at most one Issue**. The session running it is the **Orchestrator**: it takes the work, launches the agents, relays their work through the PR, and decides when the run is finished. It never writes product code. The loop's words (Owner, Queue, Claim, Lane, Iteration, Verdict, Hand-off, Resume, Rework) are defined in `${CLAUDE_PLUGIN_ROOT}/skills/run/CONTEXT.md`: read it first.

| Agent | Does | Edits code |
|---|---|---|
| `dev-loop:developer` | implements the Issue, answers findings | yes |
| `dev-loop:reviewer` | gives the Verdict, after trying the change | no |
| `dev-loop:designer` | Design Briefs, consults, Advice | no |
| `dev-loop:architect` | Technical Briefs, consults, Advice | no |

The daily jobs (Briefs, After-merge Checks, the weekly look, the Audit) are in `${CLAUDE_PLUGIN_ROOT}/skills/daily-run/SKILL.md`.

TODO: the agents name model aliases (`opus`, `sonnet`), so a new model behind an alias moves the Auditor's week-on-week figures without a PR. Pinning exact versions in the agent files would hold them still.

## The profile

The roles are the same in every repository; the repository is not. Each repository describes itself in `docs/agents/dev-loop.md` on its default branch: its Autonomy Level, GitHub slug, people, commands, areas and the files that are the loop's own rules (the plugin's README has the template). Every role reads the profile, the root `CLAUDE.md` and the nearest `CLAUDE.md` of every area it touches before it starts. Where these instructions name a command by its purpose ("the verify command"), the profile gives the real one. A required entry that is missing stops the run with a message naming it; a missing optional one skips its step, and the PR says so under Not verified.

All feedback lives on the PR as comments. A loop comment starts with a bold marker (`**Dev loop`, `**Developer`, `**Reviewer`, `**Designer`, `**Architect`, `**Auditor`, `**Design Brief`, `**Technical Brief`); any other comment is a human's, even from the same account.

## GitHub access

Cloud sessions reach GitHub through a proxy that allows only repo-scoped REST endpoints (`repos/<owner>/<repo>/...`): no GraphQL, so no `gh issue`, `gh pr` or `gh project` commands. Every role uses `gh api` against REST, or plain `git`. Read a list that can run past one page with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/gh-all.sh" <path> [<jq filter>]` (called `gh-all` below), never `gh api --paginate`, which breaks on the second page there. The calls that are easy to get wrong, with `R=repos/<owner>/<repo>`:

- blockers: `gh api $R/issues/<N>/dependencies/blocked_by`; what it blocks: `.../dependencies/blocking`; sub-issues: `.../sub_issues`
- the PR diff: `gh api $R/pulls/<PR> -H "Accept: application/vnd.github.diff"`
- a draft PR: `gh api $R/pulls -f title=<title> -f head=<branch> -f base=<default> -F draft=true -F body=@<file>`
- mark ready (no REST route): the GitHub MCP tool `update_pull_request` with `draft: false` in a cloud session, `gh pr ready <PR>` locally; `draft: true` or `gh pr ready --undo` puts it back

## Lanes

An Issue waits for one role at a time, set by its label: `ready-for-agent` (the Queue) for a Dev Loop, `needs-design` for the Designer, `needs-architecture` for the Architect. `needs-info` means it waits on a human.

An Issue needs a Brief before the build when it has none of that kind yet and its text calls for one:
- **Design**: a new screen or flow, a new component or design token, or a visual change no accepted ADR or existing pattern settles.
- **Architecture**: a new port, adapter, aggregate, project or external dependency, a change to a public contract or to infrastructure, anything worth an ADR.

When unsure, it needs none: the Developer can still consult. Both needed: Design first. An agent moves an Issue between Lanes at most three times between Hand-offs; the fourth move becomes a Hand-off instead, so a human settles anything that keeps bouncing. Each move is a comment, `**Dev loop Lane move** (<n> of 3): <from> to <to>. <why>`, so it can be counted.

## Step 0: Preflight

Record the start time (`date -u +%s`). Stop with a one-line report unless: the profile exists on the default branch, `gh api $R` succeeds, and `git status --porcelain` is empty. Then `git fetch origin <default> && git checkout --detach origin/<default>`. Print the Owner line: `Owner: <login>`, or `Owner: not set (LOOP_OWNER is unset), taking unassigned Issues only`.

## Step 1: Housekeeping, then Reworks

The loop's PRs are those whose branch starts with `ai/<N>-`, `<N>` being the Issue. Only this Owner's count: Issues assigned to `$LOOP_OWNER`, or unassigned ones when it is unset.

1. **Declines.** Among the 50 most recently updated closed PRs, a loop PR closed without merging: when its Issue is still open and has no Hand-off since, remove `ready-for-agent`, add `needs-info`, and post a Hand-off giving the human's reason (their last comment or review) or `No reason given.` When its Outcome says `The rest of #<N> is #<F>`, take #F out of the Queue too (`needs-info`), so the rest of a declined change is not built.

   TODO: Declines reads only the 50 most recently updated closed PRs, so a Decline pushed out of that list while the loop was paused is never handed off. Paging back to the latest claim comment's time would close the gap.
2. **Stalled claims.** An Issue whose newest claim is more than 12 hours old, in no Lane and not waiting on a human, with nothing posted or pushed by its run since: its run died. Add `needs-info` and post a Hand-off saying so, naming any branch or PR it left.
3. **Reworks.** An open loop PR whose latest `APPROVED` or `CHANGES_REQUESTED` review requests changes, submitted after its head commit, with no Hand-off since. Take the one that waited longest, Claim it (Step 3), and go to Step 4: Iteration 1 answers that review. A Rework is the run's one piece of work.

## Step 2: Take an Issue from the Queue

List the Queue (`gh-all "$R/issues?labels=ready-for-agent&state=open&sort=created&direction=asc" '.[] | select(has("pull_request") | not)'`), `bug` first, then oldest first. Take the first that is unassigned or assigned to the Owner (unassigned only without one), is not an Epic (no `[Epic]` title, no sub-issues), and has no open blocker. A branch or PR it already has is fine: that is a Resume. With none, end with `The Queue has nothing for <login>.` and touch nothing. A run never files work of its own.

## Step 3: Claim it

With the profile's claim command when it has one, otherwise by hand: post `**Dev loop claim** \`<run id>\`, Owner: <login>.` (the run id is the UTC time and a random suffix), remove `ready-for-agent` and `needs-info`, assign the Owner, wait 5 seconds, and read the claim comments since the Issue entered the Queue. The earliest one holds it; when that is not this run's, delete this run's comment, undo the assignment, and go back to Step 2.

Then:
1. Read the parent Epic for context, and note its number for the PR.
2. When it needs a Brief ("Lanes"), move it to that Lane and go back to Step 2: it is not this run's work.
3. Look for earlier work (`git ls-remote --heads origin "ai/<N>-*"`, an open loop PR). None: `git checkout -b ai/<N>-<slug> && git push -u origin ai/<N>-<slug>`. Some: **Resume** from the newest `**Dev loop Hand-off**`. Check each item under its Needed to continue against what is there now; an item counts only when you can point at it. All there: continue from the branch. Any missing: post `**Dev loop** Still missing: <items>`, add `needs-info`, and end the run.

## Step 4: Iterations

At most **4 Iterations per run**, counted as `K` from 1. In a cloud session run the profile's setup command once first. Every launch prompt is self-contained, since a subagent starts with no context. Every agent ends its final message with `DURATION: <seconds>`; keep the sum per role for the closing note or the Hand-off, so the Auditor can see where the time goes.

**4a. Developer.** Launch `dev-loop:developer` with the Issue (number, title, URL, Epic), the Owner line, `K`, the branch, the PR if there is one, and what to do: implement and open the draft PR; or answer the Verdict, the human review or the Hand-off at a URL. Add the URLs of the Issue's Briefs and of this run's consult answers. It returns the PR, branch and head SHA. On `BLOCKED: <reason>`, go to "Hand-off".

**Consults.** When it ends with `NEEDS_DESIGN: <question>` or `NEEDS_ARCHITECTURE: <question>`, launch that role with the Issue, the PR, `K` and the question. It posts its answer as numbered Decisions and returns the URL. Relaunch the Developer for the same Iteration with it. A consult is not an Iteration.

**4b. Advice.** The Designer advises when the Issue has a Design Brief or it answered a consult this run, the Architect likewise. Launch them together with the Issue, the PR, `K` and the head SHA. Each posts one Advice comment and returns its URL.

**4c. Verdict.** Launch `dev-loop:reviewer` with the same, the Advice URLs, and on a Rework the human review's URL. It posts one Verdict.

**4d. Decide.** `APPROVE` for the head (or for an earlier commit that only Role Log entries followed): push the Orchestrator's Role Log entry if it has one, mark the PR ready, go to Step 5. Otherwise, below 4 Iterations, start the next with the Verdict's URL. Otherwise, "Hand-off".

## Step 5: Green, then merge or hand over

1. On a merge conflict, have the Developer merge the default branch in (never a rebase or force push) and verify again.
2. Wait for every check on the head to finish, reading the head again before each look: any role's push moves it.
3. **Blocked from outside.** When what holds the PR is not in its diff, no change to the PR can fix it: a check that fails the same way on the default branch alone, a check still queued 10 minutes after the push (no runner, a billing or spending limit, a GitHub outage), a job the runner cancels or times out, a service the check needs that is down. Spend at most 10 minutes on it, and change nothing in the PR:
   - re-run the failed jobs once (`gh api -X POST $R/actions/runs/<run>/rerun-failed-jobs`);
   - when a change can fix the cause (the default branch, a workflow setting), launch the Developer to make it on a `fix/` branch off the default branch, as a separate draft PR that names the blocked one.

   Unless the re-run cleared it, go to "Hand-off", linking the fix PR. The loop never merges a fix PR, never keeps waiting, and never weakens a check to get around the blocker.
4. On a failed check the PR does cause, put the PR back to draft and launch the Developer with the job log, up to 3 times, each fix followed by a new Verdict on the new head. A `CHANGES_REQUESTED` here goes to "Hand-off".
5. All green on an approved head: read the Autonomy Level from the profile and decide whether it lets this PR merge. When it does and the head holds the current default branch (`gh api $R/compare/<default>...<head> --jq .behind_by` is `0`; otherwise update the branch and go back to 2), squash-merge it once with `gh api -X PUT $R/pulls/<PR>/merge -f merge_method=squash -f commit_title="<PR title> (#<PR>)" -f commit_message="Closes #<N>"`. A refused merge is never retried another way. When the level does not allow it, leave it to a human.
6. Post the closing note, and on a follow-up Issue the Verdict's `[nit, follow-up]` findings.

TODO: a merge by another loop between the `behind_by` check and the merge goes untested with this PR; only a merge queue closes it.

### Autonomy Level

| Level | The loop merges | A human merges |
|---|---|---|
| 0 | nothing | every PR |
| 1 | an approved, green `ai/` PR whose Briefs needed no approval and settled nothing, that changes no infrastructure and none of the loop's own rules | the rest |
| 2 | an approved, green `ai/` PR that changes none of the loop's own rules | a PR that changes them |

The loop's own rules are the files the profile lists under that name. As a guide for the Auditor: raise 0 to 1 at 80% first-time acceptance over the last 20 finished `ai/` PRs, and 1 to 2 at 90% over the 50 after that; lower it below 80% (from 2) or 70% (from 1), and by one at once when a merged `ai/` PR is reverted.

### Closing note

At most seven one-line bullets, for the human deciding on the merge:

```
**Dev loop** closing note (Owner: <login>, PR #<PR>)

- Iterations: <K> of 4, <n> consults; <what the last Verdict changed, or "approved first time">
- Approved: <short sha> ([Verdict](<URL>))
- CI: [green on <short sha>](<URL>)
- Merge: merged | left to a human: <the rule> | refused: "<GitHub's answer>"
- Filed: #<N> (<role>: <what it is>)
- Time: <wall clock>; <role> <time>, for each role that ran
- For you: <anything left, or a refused action and where it is written up>
```

## Hand-off

A run stops without approval at the Iteration cap, after 3 failed CI fixes, when something outside the PR blocks it (Step 5), or on `BLOCKED`. It leaves the PR as a draft and the branch in place, adds `needs-info`, and posts on the Issue, for a reader with none of its context:

```
**Dev loop Hand-off** (Owner: <login>, PR #<PR>, Iteration <K> of 4)

**Goal:** <the Issue's Goal>
**Should deliver:**
- done: <criterion, shortened>, <where it shows>
- open: <criterion, shortened>, <what is missing>
**Why it stopped:** <one or two sentences>
**Needed to continue:**
- <each thing a human provides that a later run can check on its own>
**Where the work stands:** branch `ai/<N>-<slug>` at <short sha>, PR #<PR>, open findings <links>
**Time:** <wall clock>; <role> <time>, for each role that ran
```

When a check stopped it, Why it stopped says what the check protects (the failing assertion quoted), whether the PR's diff reaches what it reads, and how it behaves on the default branch alone. When something outside the PR stopped it, Why it stopped quotes what GitHub or the job said, says what was tried and links the fix PR if there is one, and Needed to continue names what a person must do (restore billing, bring a runner back, fix the default branch). A human continues by providing what is needed and putting the Issue back in the Queue, or by requesting changes on the PR.

## Follow-up Issues

A PR closes exactly one Issue and carries one Story whole. When an Issue holds more than one logical change, the Developer builds the first and files the rest as a follow-up Issue: cut where the subjects divide, never by size. The follow-up quotes, word for word, every acceptance criterion the PR does not deliver, links the Issue's Briefs, takes its labels, assignee, Epic and milestone, is blocked by the Issue, and gets `ready-for-agent` last, once its links read back. The Issue's own criteria are never edited; a comment on it says which went where.

## Role Logs

A role writes an entry only when it accepted a Shortcut or noticed a problem it did not file: `docs/agents/logs/<role>/<date>-pr-<N>.md`, one per role per PR, in that PR. A Developer whose diff adds a `TODO: ` marker always writes one.

```markdown
# <Role> log: PR #<N>

**Issue:** #<issue>
**Outcome:** <one sentence>

## Shortcuts
- `<path>`: <the compromise, why, what would remove it>

## Noticed, not filed
- <the problem, where, why it was not filed>
```

Roles other than the Developer push their entry from a worktree of their own, never the shared checkout. A commit that adds only entries keeps an approval: it holds when `gh api $R/compare/<approved>...<head> --jq '.status, (.files[].filename | select(test("^docs/agents/logs/") | not))'` prints `ahead` and nothing else.

## Guard rails

- One Issue per run, and only one from the Queue or a Rework on this Owner's PR.
- No agent files an Issue without a human, except the daily run's roles, a finding that is not the PR's (always `needs-triage`), and the Developer's follow-up.
- **Never wait on what the PR did not cause.** At most 10 minutes, any fix in a separate PR, then a Hand-off (Step 5).
- **A refused action stays refused.** When a permission check, the proxy or GitHub refuses an action, the agent reports what it tried and the refusal in its own words, and carries on with the rest. Nobody performs it another way, and no other agent does it in its place. A command that merely failed (a typo, a missing tool) was not refused: fix it.
- Never edit an Issue's acceptance criteria or an accepted ADR.
- Never push to the default branch, force-push, merge outside Step 5, apply infrastructure, deploy, or close an Issue by hand.
- Every repository rule holds for every agent: no AI attribution, no dashes as punctuation, every shortcut marked `TODO: `.
