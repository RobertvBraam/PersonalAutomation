---
name: run
description: >-
  Run one Dev Loop: pick up a human's Rework on one of the Owner's PRs first,
  otherwise Claim the oldest Issue in the Queue, bugs first (open, labelled
  ready-for-agent, unassigned or assigned to the loop's Owner), route it to a
  Lane when it needs a Brief first, then run Iterations of the developer agent
  against the reviewer agent (advised by the designer and architect agents)
  until the reviewer approves the head commit. Resumes stopped work from its
  Hand-off and leaves a Hand-off when it cannot finish. Ends with a
  mergeable, CI-green PR, merged by the loop when the repository's Autonomy
  Level allows it and by a human otherwise. Talks to GitHub only through the
  repo-scoped REST API, so it runs in cloud sessions. Use when invoked as
  /dev-loop:run (optionally with an Issue number, or a description to draft a
  new Issue from), typically from a scheduled routine, in a repository that
  has a docs/agents/dev-loop.md profile.
model: opus
effort: xhigh
---

# Dev loop

One run of this skill ships **at most one Issue**. The session running it is the **Orchestrator**: it takes the work, launches the agents of this plugin, relays their work through the PR, and decides when the run is finished. It never writes product code. The words in bold capitals (Owner, Queue, Claim, Iteration, Hand-off, Resume, Rework, Decline, Verdict) mean what `${CLAUDE_PLUGIN_ROOT}/skills/run/CONTEXT.md` says. Read it first.

| Agent | Role | Edits code |
|---|---|---|
| `dev-loop:developer` | implements the Issue, answers review findings | yes |
| `dev-loop:reviewer` | the Verdict: the Issue and its Briefs, tests, correctness, house rules; tries the change in the running application | no |
| `dev-loop:designer` | Design Briefs, consults and Advice: visuals, copy, translations, accessibility | no |
| `dev-loop:architect` | Technical Briefs, consults and Advice: code structure, tests, architecture | no |
| `dev-loop:auditor` | the weekly Audit, launched by `/dev-loop:daily-run` | no |

TODO: the agents name model aliases (`opus`, `sonnet`), so a new model behind an alias moves the Auditor's week-on-week figures without a PR. Pinning exact model versions in the agent files would hold them still.

The daily jobs of the Designer, the Architect and the Auditor (Briefs, After-merge Checks, the weekly look, Filing, the Audit) are in `${CLAUDE_PLUGIN_ROOT}/skills/daily-run/SKILL.md`.

## The profile

The roles are the same in every repository; what a repository is made of is not. Each repository that runs the loop describes itself in `docs/agents/dev-loop.md` on its default branch, the **profile**: its Autonomy Level, its GitHub slug and people, the commands for each need (set up, verify, test, run the application, upload Evidence), its areas (what renders a user interface, where the design tokens and components live, where ADRs, plans and contracts live, what is infrastructure) and the files that are the loop's own rules. The plugin's README lists its sections.

Every role reads the profile, the root `CLAUDE.md` and the nearest `CLAUDE.md` of every area it touches before it starts, and passes nothing on from memory. Where these instructions name a command or a path by its purpose ("the profile's verify command", "the UI paths"), the profile gives the real one. A profile that lacks what a step needs is a reason to stop, not to guess: the run ends with a one-line report naming the missing entry. An optional entry (marked so in the README) that is missing skips its step, and the PR or comment says so under Not verified.

All feedback lives on the PR as comments, so the human reviewer sees the whole back-and-forth. GitHub does not let an account approve or request changes on its own PR, so Verdicts are PR comments carrying a Verdict marker ("Verdict protocol"), not formal reviews.

A loop comment starts with a bold marker (`**Dev loop`, `**Developer`, `**Reviewer`, `**Designer`, `**Architect`, `**Auditor`, `**Design Brief`, `**Technical Brief`). Any other comment is a human's: loops and humans may post from the same account, so the marker is how they are told apart.

## Invocation

- `/dev-loop:run`: a Rework if one is waiting (Step 1), otherwise the oldest Issue in the Queue, `bug` Issues first (Step 2).
- `/dev-loop:run 123` (or a URL, or `owner/repo#123`): that Issue. It must have a Rework waiting, or be in the Queue for this loop (Step 2's rules). If not, report which rule it fails and stop.
- `/dev-loop:run <description>`: an on-demand run with no Issue yet. Draft the Issue in the Story shape ("Filing" in the daily-run skill, without `## Findings`), show it, and ask a human to confirm it. Only after a clear yes, file it with `ready-for-agent` (assigned to the Owner when one is set), its body ending with `Filed by the Orchestrator.`, and continue as `/dev-loop:run <new number>`. With nobody there to confirm, stop.

A scheduled run never creates its own work: it never files an Issue (only the daily run's roles do, and the Developer for the rest of an Issue it cuts), and with nothing in the Queue it ends without touching anything.

## The Owner

`$LOOP_OWNER` is the GitHub login of the human this loop runs for.

| | `LOOP_OWNER` set | `LOOP_OWNER` unset |
|---|---|---|
| Queue Issues it may take | unassigned, or assigned to the Owner | unassigned only |
| The Claim assigns | the Owner | nobody |
| Its PRs (Rework, Decline) | `ai/` PRs whose Issue is assigned to the Owner | `ai/` PRs whose Issue is unassigned |

An unset Owner is never silent. The run's first line of output says `Owner: not set (LOOP_OWNER is unset), taking unassigned Issues only`, and the claim comment, the PR body and every Hand-off say `Owner: not set`. There is no limit on open PRs.

## Session name

A run names its session after its work: `<repo> issue-<N>` once its Claim holds an Issue, then `<repo> issue-<N> pr-<PR>` once the Issue's loop PR exists. Rename with the session's own title tool (load it with ToolSearch when it is deferred): in the desktop app `mcp__ccd_session_mgmt__set_session_title` with `session_id: "self"`, in a cloud session (`CLAUDE_CODE_REMOTE=true`) `mcp__claude-code-remote__set_session_title` with the id `mcp__claude-code-remote__get_session` returns without a `session_id`. A refused or missing rename goes in the run's last message and nothing more.

## GitHub access: REST only

Cloud sessions reach GitHub through a proxy that allows **only repo-scoped REST endpoints** (`repos/<owner>/<repo>/...`). It refuses GraphQL, and with it Projects boards and every `gh` command built on GraphQL (`gh issue list/view`, `gh pr create/view/diff/checks/ready/checkout/comment`, `gh project`). So the Orchestrator and every agent use `gh api` against REST, or plain `git`, everywhere. `gh auth status` may call the token invalid there while REST calls work; ignore it.

**Lists that can run past one page** are read with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/gh-all.sh" <path> [<filter>]` (called `gh-all` below), never `gh api --paginate`: in a cloud session `--paginate` breaks on the second page, because GitHub's `Link` header points it at a path the proxy refuses. The script asks for pages of 100 by number; leave `per_page` and `page` out of the path.

With `R=repos/<owner>/<repo>` from the profile:

| Need | Command |
|---|---|
| Issue | `gh api $R/issues/<N>` |
| The Queue | `gh-all "$R/issues?labels=ready-for-agent&state=open&sort=created&direction=asc" '.[] \| select(has("pull_request") \| not)'` |
| Blockers | `gh api $R/issues/<N>/dependencies/blocked_by` |
| Issues #N blocks | `gh api $R/issues/<N>/dependencies/blocking --jq '.[] \| select(.state == "open") \| .number'` |
| Open loop PRs | `gh api "$R/pulls?state=open&per_page=100" --jq '.[] \| select(.head.ref \| startswith("ai/"))'` |
| Recently closed loop PRs | `gh api "$R/pulls?state=closed&sort=updated&direction=desc&per_page=50" --jq '.[] \| select(.head.ref \| startswith("ai/"))'` |
| Reviews on a PR | `gh-all $R/pulls/<PR>/reviews` |
| A review's inline comments | `gh-all $R/pulls/<PR>/reviews/<review id>/comments` |
| A commit's date | `gh api $R/commits/<sha> --jq .commit.committer.date` |
| Open a draft PR | `gh api $R/pulls -f title=<title> -f head=<branch> -f base=<default> -F draft=true -F body=@<file>` |
| Edit a PR's body | `gh api -X PATCH $R/pulls/<PR> -F body=@<file>` |
| PR head, branch, mergeability | `gh api $R/pulls/<PR> --jq '{sha: .head.sha, branch: .head.ref, mergeable, state: .mergeable_state}'` |
| PR diff | `gh api $R/pulls/<PR> -H "Accept: application/vnd.github.diff"` |
| PR changed files | `gh-all $R/pulls/<PR>/files '.[].filename'` |
| Comment on a PR or Issue | `gh api $R/issues/<N>/comments -F body=@<file> --jq .html_url` |
| Read comments | `gh-all $R/issues/<N>/comments` |
| Edit an Issue's body | `gh api -X PATCH $R/issues/<N> -F body=@<file>` |
| Open Issues, without PRs | `gh-all "$R/issues?state=open" '.[] \| select(has("pull_request") \| not) \| {number, title, labels: [.labels[].name], updated_at}'` |
| Files changed between two commits | `gh api $R/compare/<base>...<head> --jq '.files[].filename'` |
| CI checks on a commit | `gh api $R/commits/<sha>/check-runs --jq '.check_runs[] \| {name, status, conclusion, id}'` |
| Failing job log | `gh api $R/actions/jobs/<check run id>/logs` |
| Add a label | `gh api $R/issues/<N>/labels -f "labels[]=<label>"` |
| Remove a label | `gh api -X DELETE $R/issues/<N>/labels/<label>` (404 when it is not there) |

Filing an Issue and merging a PR are written out with the repository named, never through `$R` and never chained to another command, so a narrow allow rule in the repository's settings can match them ("Filing" in the daily-run skill, Step 5).

A cloud session cannot delete a branch (its proxy refuses it), so nobody tries and nobody reports a leftover branch. A branch an agent pushes beside its PR's own (a measurement, an experiment) is named `scratch/<N>-<what>` after its Issue.

## Lanes

An Issue waits for one role in a Lane, set by its label: the Queue (`ready-for-agent`) for a Dev Loop, Design (`needs-design`) for the Designer, Architecture (`needs-architecture`) for the Architect. Waiting on a human (`needs-info`) is not a Lane.

**Which Lane an Issue needs.** One with no Brief of that kind yet (an Issue comment starting `**Design Brief**` or `**Technical Brief**`, the newest of each kind counting, or one its `Briefs:` line links) whose text calls for one:

- **Design**: a new screen or flow, a new component, a new or changed design token, or a layout change that no accepted ADR, existing pattern, component or token settles.
- **Architecture**: a new port, adapter, aggregate or project, a new external dependency, a change to a public contract, a change to infrastructure, anything worth an ADR.

An Issue whose outcome an accepted ADR already fixes is a standard change and needs no Brief. When unsure, it needs none: the Developer can still consult. An Issue that needs both goes to Design first.

**A Lane move** is an agent taking an Issue from one Lane to another. A human changing a label is not one, and neither is moving an Issue to `needs-info`. An Issue makes at most three Lane moves between Hand-offs, so a human settles anything that keeps bouncing. Before each move:

1. Count the moves since the latest Hand-off: `gh-all $R/issues/<N>/comments '.[].body | select(startswith("**Dev loop ")) | split("\n")[0]' | awk '/^\*\*Dev loop Hand-off/ {n = 0} /^\*\*Dev loop Lane move/ {n++} END {print n + 0}'`
2. At 3, do not make it: remove the Lane label, add `needs-info`, and post a Hand-off whose Why it stopped is `Lane cap: a fourth Lane move, <from> to <to>`.
3. Otherwise remove the old Lane's label (and `needs-info`), add the new one, and post `**Dev loop Lane move** (<n + 1> of 3): <from> to <to>. <why, in one sentence>`.

## Step 0: Preflight

Abort with a one-line report if any check fails:

0. Record the run's start time (`date -u +%s`).
1. Read the profile from the default branch. It exists and names the repository; `gh api $R --jq .default_branch` succeeds.
2. `git status --porcelain` is empty.
3. `git fetch origin <default> && git checkout --detach origin/<default>` (this works in a worktree and in a cloud session alike).
4. Print the Owner line.

## Step 1: Declines, Stalled claims and Reworks first

The loop's PRs are those whose branch starts with `ai/`; the Issue is the `<N>` in `ai/<N>-<slug>`. Only this Owner's count.

1. **Declines.** Each loop PR of this Owner among the recently closed ones that closed without merging (`merged_at` is null):
   - **Its follow-up Issue**, when the PR's Outcome says `The rest of #<N> is #<F>`: when #F is open, carries `ready-for-agent` and has no `**Dev loop follow-up held**` comment after the PR closed, remove `ready-for-agent`, add `needs-info` and post `**Dev loop follow-up held** (PR #<PR> was closed without merging)`, saying it waits until a human closes it or puts it back in the Queue.
   - **Its Issue**, when still open with no Hand-off after the PR closed: remove `ready-for-agent`, add `needs-info`, post a Hand-off. Why it stopped: `Declined: PR #<PR> was closed without merging`, then the human's reason (their last comment or review on the PR), or `No reason given.` Needed to continue: a human edits the Issue and puts it back in the Queue, or closes it.

   TODO: Declines reads only the 50 most recently updated closed PRs, so a Decline pushed out of that list while the loop was paused is never handed off. Paging back to the latest claim comment's time would close the gap.
2. **Stalled claims.** An open Issue of this Owner whose newest `**Dev loop claim**` is more than 12 hours old, that carries none of `ready-for-agent`, `needs-info`, `needs-design` and `needs-architecture`, with no Hand-off, time report, Lane move or `Still missing` note after the claim, no open loop PR with a head commit after it, and no loop PR merged or closed after it. When the profile names a stalled-claims command, run it; otherwise apply this rule yourself. For each: add `needs-info`, then post a Hand-off that marks every acceptance criterion `not checked` and what was done `not known`, with Why it stopped `Stalled: the run that claimed it on <date> left no PR, Hand-off or time report`, and Where the work stands naming any branch or PR. Declines and Stalled claims are housekeeping: handle every one, then carry on.
3. **Reworks.** An open loop PR of this Owner has a Rework waiting when its latest `APPROVED` or `CHANGES_REQUESTED` review is `CHANGES_REQUESTED`, submitted after its head commit, with no Hand-off on its Issue since. Take the one that has waited longest: Claim it (Step 3) with the review's `submitted_at` as the time the work became available, name the session, check out its branch and go to Step 4 with a fresh Iteration cap. Iteration 1 answers the human's review the way it would answer a Verdict's blocking findings. A Rework is the run's one piece of work.

## Step 2: Take an Issue from the Queue

1. List the Queue, oldest first: the Issues labelled `bug` first, so a Regression is fixed before new work starts.
2. A candidate must satisfy **all** of: it is routed to this loop (unassigned, or assigned to the Owner); it is not an Epic (the title does not start with `[Epic]` and `sub_issues_summary.total` is 0); it has no open blocker (every `dependencies/blocked_by` entry is closed, and the parent Epic states no ordering that is not met yet).
3. A branch or PR that already exists for the Issue does not disqualify it: putting stopped work back in the Queue is how a human asks for a Resume.
4. The first candidate that passes is the Issue. If none does, end the run with `The Queue has nothing for <login>.` (or `for a loop without an Owner.`) and touch nothing.

## Step 3: Claim it

Before any code exists, Claim the Issue with the profile's claim command when it names one, otherwise by hand:

1. Post `**Dev loop claim** \`<run id>\`, Owner: <login>. The earliest claim since <since> holds this Issue; any later one backs off.`, where the run id is the UTC time and a random suffix, and `<since>` is when the work became available (the last time the Issue was labelled `ready-for-agent`, from `$R/issues/<N>/events`; a Rework passes its review's time).
2. Remove `ready-for-agent` and `needs-info`, and assign the Owner when one is set.
3. Wait 5 seconds, then read the claim comments posted since `<since>`. When the earliest is this run's, the run holds the Issue. Otherwise delete this run's comment, unassign the Owner when this run assigned them, and go back to Step 2 for the next candidate.

When the claim command prints ports (a repository whose application runs once per loop on a machine says so in its profile), every agent that runs the application gets them in its prompt. Then:

1. Read the parent Epic for context (`parent_issue_url`), and note its number for the PR's `Part of #<epic>` line.
2. **Route it** when it needs a Lane: make the Lane move to Design, or to Architecture when it needs only that. A routed Issue is not this run's work: go back to Step 2.
3. Look for earlier work: a branch (`git ls-remote --heads origin "ai/<N>-*"`) or an open loop PR. With none, `git checkout -b ai/<N>-<slug> && git push -u origin ai/<N>-<slug>`, then Step 4. With some, this is a Resume.

### Resume

1. Read the newest Issue comment starting `**Dev loop Hand-off**`. Without one, continue from the branch and PR as they stand.
2. Check each item under **Needed to continue** against what is there now: the Issue body, the comments and reviews posted after the Hand-off, the PR. An item counts only when you can point at it.
3. **All there**: check out the branch (or a new `ai/<N>-<slug>` from the default branch when the Hand-off says the work is abandoned) and go to Step 4 with a fresh Iteration cap.
4. **Any missing**: post `**Dev loop** Still missing: <X>` (one line per item, linking the Hand-off), add `needs-info` and end the run. No agent is launched.

## Step 4: Iterations

Cap: **4 Iterations per run.** Keep a counter `K`, starting at 1. In a cloud session run the profile's setup command once before the first one, so a run with nothing to do still ends within a minute.

**4a. Developer.** Launch `dev-loop:developer`. Its prompt is self-contained, since subagents start with no context: the Issue number, title, URL and parent Epic; the Owner line (`Owner: <login>` or `Owner: not set (LOOP_OWNER is unset)`); `K` and whether it is its first time on the Issue this run; the ports, when there are any; and what to do:
- Iteration 1 of new work: the claimed branch and "implement the Issue and open the draft PR",
- Iteration 1 of a Resume: the branch, the PR if any, the Hand-off URL and what answered each of its items,
- Iteration 1 of a Rework: the PR and the human review's URL,
- Iteration 2 and later: the PR and the previous Verdict's URL,
- the URLs of the Issue's Briefs and of this run's consult answers, and on a follow-up Issue its `**Dev loop findings carried**` comment.

It returns the PR number, branch, head SHA, and the follow-up Issue it filed when it cut the work. On `BLOCKED: <reason>`, go to "Hand-off".

**Consults.** If it ends with `NEEDS_DESIGN: <question>` or `NEEDS_ARCHITECTURE: <question>`, launch the Designer or Architect with the Issue, the PR if any, `K`, the question, whether it is its first time on the Issue this run, and the line "a finding that is not this PR's is filed as the daily-run skill's Filing says". It posts its answer and returns the URL, each Issue it filed and each finding it could not file. Relaunch the Developer for the same Iteration with the answer. A consult is not an Iteration.

**4b. Advice.** The Designer advises when the Issue has a Design Brief or it answered a consult this run, the Architect likewise; launch both in one message when both do. Each gets the Issue, the PR, `K`, the head SHA, whether it is its first time, the ports when there are any (the two run the application side by side, so the Designer takes the default ports and the Architect the run's), and the line on filing. Each posts one Advice comment and returns its URL, what it filed, and `DURATION`.

**4c. Verdict.** Launch `dev-loop:reviewer` with the same, the Advice URLs, and on a Rework the human review's URL. It posts one Verdict and returns it. Advice never holds a PR back: only the Verdict decides.

**4d. Decide.**
- `APPROVE` for the current head, or for an earlier one that only Role Log entries followed ("Role Logs"): record the Orchestrator's Role Log entry when it has something to record, mark the PR ready, and go to Step 5. The entry comes first because a push to a ready PR starts CI again.
- Otherwise, if `K < 4`: increment `K` and go to 4a with the Verdict's URL.
- Otherwise: "Hand-off".

**Mark the PR ready** with the GitHub MCP tool `update_pull_request` and `draft: false` in a cloud session, or `gh pr ready <PR>` locally. With neither available, the PR stays a draft and the closing note asks the human to mark it ready.

## Step 5: Get the PR mergeable and green

1. Read `mergeable` and `mergeable_state`. On a conflict, have the Developer merge the default branch in (never a rebase, which needs a force push), verify and push.
2. Watch the check runs on the head SHA every 60 seconds or so until none is queued or in progress. Read the head again before each poll: any role's push moves it.
3. On a failed check, first run what failed on the default branch alone, in a worktree of `origin/<default>`. When it fails there the same way, the PR did not cause it: go to "Hand-off" with the check explained ("Explaining a check") and the fix on the default branch as Needed to continue. Otherwise launch the Developer with the check run's name and job log. Up to 3 fix attempts.
4. Put the PR back to draft before a fix (`update_pull_request` with `draft: true`, or `gh pr ready --undo <PR>`), then launch the Reviewer once more on the new head, record the Orchestrator's Role Log entry when the fix gave it one, mark the PR ready and go back to 2. A `CHANGES_REQUESTED` here goes to "Hand-off".
5. When the Reviewer approved the head (or an earlier SHA that only Role Log entries and merges of the default branch followed) and every check on the head is green:
   - replace the PR body's `CI:` line with a link to the CI run on the head,
   - read the Autonomy Level from the profile on the default branch and decide whether it lets this PR merge ("Autonomy Level"); nothing but you checks it,
   - when it does, check the head holds the current default branch (`gh api $R/compare/<default>...<head sha> --jq .behind_by`). Above `0`, update it with `gh api -X PUT repos/<owner>/<repo>/pulls/<PR>/update-branch -f expected_head_sha=<head sha>` and go back to 2. On `0`, merge it once, as one squash commit with a message you write: `gh api -X PUT repos/<owner>/<repo>/pulls/<PR>/merge -f merge_method=squash -f commit_title="<PR title> (#<PR>)" -f commit_message="Closes #<N>"`. When GitHub refuses, never retry or merge another way: quote its answer in the closing note,
   - when the level does not allow it, do not merge: the closing note names the rule,
   - post the closing note, post the approving Verdict's `[nit, follow-up]` findings on the follow-up Issue when there is one, post the time report, send the telemetry, and report the PR URL.

   TODO: a merge by another loop between the `behind_by` check and the merge goes untested with this PR; only a merge queue closes it.

Never close the Issue by hand: `Closes #N` closes it when the PR merges. A human who wants more changes requests them in a review, which the next run picks up as a Rework.

### Autonomy Level

| Level | The Orchestrator merges | A human merges |
|---|---|---|
| 0 | nothing | every PR |
| 1 | an approved, green `ai/` PR whose Issue had no Brief that asked for approval or settled an addition (the newest Briefs' `**Approval:**` says `not needed` and `**Settled:**` says `None`), that changes no infrastructure and none of the loop's own rules | the rest |
| 2 | an approved, green `ai/` PR that changes none of the loop's own rules | a PR that changes them |

The loop's own rules are the files the profile lists under that name (at least the profile itself, the repository's `.claude/` settings, its CI workflows and its verify script). A human merges a change to them at every level. When GitHub enforces no branch protection, only these instructions hold the loop to its level.

The Auditor weighs the level every week, as a guide: raise 0 to 1 at 80% first-time acceptance over the last 20 finished `ai/` PRs, and 1 to 2 at 90% over the 50 after that; lower 2 to 1 below 80% over the last 20, and 1 to 0 below 70%; lower it by one at once when a merged `ai/` PR is reverted.

### Closing note

A human reads it to decide whether to merge, so it is at most seven one-line bullets:

```
**Dev loop** closing note (Owner: <login> | not set, PR #<PR>)

- Iterations: <K> of 4, <n> consults; <what the last Verdict changed, or "approved first time">
- Approved: <short sha> ([Verdict](<URL>))
- CI: [passed on <short sha>](<URL>), marked ready | still a draft, mark it ready
- Merge: merged | left to a human: <the rule> | refused by GitHub: "<its answer>"
- Filed: #<N> (<Role>: <what it is>), for each Issue a role filed in this run
- For you: <one thing left for the human, at most two bullets>
```

Leave out `Filed` when nothing was filed and `For you` when nothing is left. A finding a role could not file, or any action the run was refused, is a `For you` bullet linking where it is written up.

## Hand-off

A run stops without approval when the Iteration cap is reached, CI stays red after 3 fix attempts, the default branch alone fails a check, the Developer reports `BLOCKED`, or the re-review in Step 5 asks for changes (and Step 1 writes one for every Decline and Stalled claim, "Lanes" one for a fourth Lane move). Then:

1. Leave the PR as a draft (put a ready one back to draft) and the branch in place.
2. Post the Hand-off on the Issue. Its reader has none of the run's context:

   ```
   **Dev loop Hand-off** (Owner: <login> | not set, PR #<PR>, Iteration <K> of 4)

   **Goal**
   <the Issue's Goal, in one or two sentences>

   **Should deliver**
   - done: <an acceptance criterion, shortened>, <where it shows: a test, a commit, a Verdict>
   - open: <an acceptance criterion, shortened>, <what is missing>

   **Done so far**
   - <what the branch implements, one line each>, or `nothing yet`

   **Why it stopped**
   <one or two sentences; for a check, the three answers below>

   **Needed to continue**
   - <one item per line, each something a human provides and a later run can check on its own>

   **Where the work stands**
   - Branch: `ai/<N>-<slug>` at <short sha>
   - PR: #<PR> (draft)
   - Open findings: <Verdict URLs and finding numbers>
   - Filed in this run: <each Issue a role filed, and each finding a role could not file>, or `nothing`
   - Next: <what a Resume does first>
   ```

   **Explaining a check.** When a check stopped the run, Why it stopped answers, each with evidence a person can check without the job log: (1) **what it protects**, in the domain's words, with the failing assertion quoted; (2) **whether the PR reaches it**: the files and inputs the check reads against the PR's diff, and the same check's result on the default branch alone; (3) **why the fix keeps it**: the fix made or proposed, and that the check still fails once what it protects is broken.
3. Add `needs-info`. The Claim already removed `ready-for-agent`.
4. When a PR exists, record the Orchestrator's Role Log entry when it has something to record.
5. Post the time report, send the telemetry, and end with a last message that gives the Hand-off's Goal, Should deliver, Done so far, Why it stopped and Needed to continue, with its link.

A human continues the work by providing what the Hand-off asks and putting the Issue back in the Queue, or by requesting changes on the PR, which is a Rework.

## Follow-up Issues

A PR closes exactly one Issue and carries one Story whole. An Issue #N that holds more than one logical change (its Tasks plan several stories, or the work divides where its subjects divide) is cut by the Developer where those subjects divide, never by size. The PR delivers the first change and says `Closes #N`; the rest is a follow-up Issue, filed once the PR exists, in the Story shape, ending `Filed by the Developer.`, and carrying:

- **Why it was cut**: a `## Cut from #N` section after the Goal: why the work was cut there, what the PR delivers, the plan for the rest, and a `Briefs:` line linking #N's newest Design and Technical Brief (`none` without), which count as the follow-up's own. Its Goal, Tasks and `## Out of scope` are #N's, divided: it asks for nothing #N did not.
- **The criteria, word for word**: each acceptance criterion of #N the PR does not deliver (in part counts as not), copied exactly. #N's own `## Acceptance criteria` stays as written, and a comment on #N says which went where:

  ```
  **Developer: follow-up filed** (PR #<PR>, follow-up #<F>)

  Cut here because <why, one sentence>.

  - Criterion <i>, "<its first words>": PR #<PR>
  - Criterion <j>, "<its first words>": #<F>
  ```
- **Labels, people and links**: #N's kind label and assignee; blocked by #N and a blocker of every open Issue #N blocks (native links); a sub-issue of #N's parent Epic and in its milestone when #N has them; and `ready-for-agent` **last**, once every link and field reads back as it should, so a refused link leaves it out of the Queue rather than in it with no blocker.

The Reviewer checks the cut. Once a Verdict approves the PR, the Orchestrator posts its `[nit, follow-up]` findings on the follow-up as `**Dev loop findings carried** (PR #<PR>, Verdict <URL>)`, and the run that takes the follow-up applies each or says in its PR why not. A later Iteration or Resume corrects the follow-up it filed and never files a second one. A Decline holds it (Step 1).

## When the Issue is wrong

- **A wrong assumption** in the Issue's text (a path, a name, a described behavior): the Developer corrects the body directly, changing only that text, and the PR says what changed and why. GitHub keeps every earlier version.
- **A wrong acceptance criterion**: no agent ever edits `## Acceptance criteria`. The Developer posts `**Developer: proposed acceptance criteria change**` quoting the criterion with the proposed text and why, and reports `BLOCKED`; the Hand-off asks a human to edit it.
- **It no longer fits its Epic or milestone**: the Orchestrator says so in a comment on the Issue and carries on with the Issue as written. No agent edits a milestone or an Epic's goal.

## Introductions and time report

**Introductions.** The first time each agent works on the Issue in a run, it posts one short comment on the Issue introducing itself (`**Developer here.** I will implement this Issue on ai/494-top-up-details and open a draft PR.`). Tell each agent in its prompt whether this is its first time.

**Timing.** Every agent reads the clock (`date -u +%s`) as its first action and ends its final message with `DURATION: <seconds>`. The Orchestrator keeps a ledger of every launch (agent, Iteration, purpose, start, seconds, and the `subagent_tokens` the Agent tool reports), never estimating a value a launch did not return.

**Report.** The last thing a run that launched an agent does is post one Issue comment:

```
**Dev loop time report** (PR #<PR>, outcome: approved | stopped)

| Agent | Launches | Iterations | Time |
|---|---|---|---|
| Developer | 3 | 1, 2, CI fix | 42m 10s |
| Reviewer | 2 | 1, 2 | 9m 05s |
| **Total run (wall clock)** | | | 1h 12m |
```

**Telemetry.** When the profile names a telemetry command, the run sends the ledger through it after the time report, as one trace: a `dev-loop.run` span with the outcome, and a `dev-loop.<role>` child span per launch. A failed send goes in the last message and never fails the run.

## Verdict protocol

Every Reviewer comment starts with exactly one of these lines:

```
**Reviewer verdict (Iteration K, <short sha>): APPROVE**
**Reviewer verdict (Iteration K, <short sha>): CHANGES_REQUESTED**
```

Findings below it are numbered and each marked `[blocking]` or `[nit]`; only `[blocking]` justifies `CHANGES_REQUESTED`. A nit for a follow-up Issue's work is `[nit, follow-up]`. Every Developer Iteration that answers findings ends with a PR comment `**Developer response (Iteration K, <short sha>)**` that answers each blocking finding by number: fixed (and how) or declined (and why). The Developer never silently ignores one.

**Consults and Advice.** A consult is posted as `**<Role> consult (Iteration K)**` on the PR (on the Issue before a PR exists): the question quoted, then numbered Decisions. Advice is `**<Role> Advice (Iteration K, <short sha>)**` on the PR, or `No Advice:` and why; it is never `[blocking]`, and the Reviewer answers each point.

## Role Logs

Each role records the Shortcuts it accepted and the problems it noticed but did not file in `docs/agents/logs/<role>/<date>-pr-<N>.md` (`<date>` from `date -u +%F`), one file per role per PR, written only when there is something to record. A Developer whose diff adds a `TODO: ` marker always writes one. After the PR merges, an entry is never edited.

```markdown
# <Role> log: PR #<N>

**Issue:** #<issue>
**Date:** <date>
**Outcome:** <one sentence: what the role delivered or decided>

## Shortcuts
- `<path>`: <the compromise, why it was accepted, what would remove it>

## Noticed, not filed
- <the problem, where it was seen, why it was not filed>
```

Write `None.` under a heading with nothing to list.

| Role | Writes | When |
|---|---|---|
| Developer | in the PR | after opening it, and in a later Iteration that adds a Shortcut |
| Reviewer, Designer, Architect | pushed to the PR's branch | after posting the Verdict or the Advice |
| Orchestrator | pushed to the PR's branch | before it marks the PR ready, or the Hand-off |

Every role but the Developer pushes its entry from a worktree of its own, never the shared checkout: `git fetch origin <branch>`, `git worktree add --detach <scratchpad>/log origin/<branch>`, write the file, `git -C <scratchpad>/log add <file>`, commit `docs(agents): <role> log for PR #<N>`, `git -C <scratchpad>/log push origin HEAD:<branch>`, `git worktree remove --force <scratchpad>/log`. On a rejected push, `git -C <scratchpad>/log pull --rebase origin <branch>` and push again.

**A commit that adds only entries keeps the approval.** An approval still holds when `gh api $R/compare/<approved sha>...<head sha> --jq '.status, (.files[].filename | select(test("^docs/agents/logs/[^/]+/") | not))'` prints `ahead` and nothing after it. Anything else sends the PR back through review.

**Checking markers.** The files PR `<N>` adds a `TODO: ` marker to, outside the logs: `gh-all $R/pulls/<N>/files '.[] | select(.filename | test("^docs/agents/logs/[^/]+/") | not) | select((.patch // "") | test("(^|\n)[+]([^\n]*[^`\n])?TOD[O]: ")) | .filename'`. Each such marker is listed in the Developer's entry.

## Guard rails

- One Issue per run: a Rework or one Issue from the Queue. Declines and Stalled claims are housekeeping.
- Never take an Issue that is not in the Queue for this loop, except a Rework on this Owner's own PR.
- No agent files an Issue without a human's confirmation, except the daily run's roles (Filing), a consult's or Advice's finding that is not the PR's (always `needs-triage`), and the Developer's follow-up Issue.
- **A refused action stays refused.** When a permission check, the session's proxy or GitHub refuses an action (a merge, a push, a delete, a filing), the agent that asked reports what it tried, the refusal in its own words, and what stays undone, and carries on with the rest. Nobody performs it another way: not the same agent by another command, not another agent in its place. A command that only failed (a missing tool, a timeout, a typo) was not refused: fix it and run it again.
- **Stop probing what you cannot see.** When two attempts to check a system you cannot watch (a cloud session, a remote runner, a deployed app) come back inconclusive, stop: report what is proven, what is not, and the cheapest way to settle it.
- Agents never edit an Issue's acceptance criteria, and never an accepted ADR.
- At most three Lane moves between Hand-offs.
- Every rule of the repository and the ways of working applies to every agent: no dashes as punctuation, no AI attribution anywhere, every deliberate shortcut marked `TODO: `, a draft PR until the Verdict approves.
- Never push to the default branch, never force-push, never merge but in Step 5 when the Autonomy Level allows the PR, never apply infrastructure or deploy, never close the Issue by hand.
