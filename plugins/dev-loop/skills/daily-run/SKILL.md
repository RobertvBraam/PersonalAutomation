---
name: daily-run
description: >-
  Run the daily run: the Designer's and Architect's Briefs for the Issues
  waiting on them, their answers to questions on a Brief, and their check of
  every PR merged since the previous run, filing what is wrong the same day;
  once a week also their look at the product as a whole and the Auditor's
  Audit. Use when invoked as /dev-loop:daily-run, optionally with designer,
  architect or auditor to run one role, in a repository with a
  docs/agents/dev-loop.md profile.
---

# Daily run

The Dev Loop builds one Issue at a time; the daily run looks after what surrounds it. Read `${CLAUDE_PLUGIN_ROOT}/skills/run/CONTEXT.md` for the words, and "The profile", "GitHub access" and "Lanes" in `${CLAUDE_PLUGIN_ROOT}/skills/run/SKILL.md`. The session that runs this skill only launches the roles: it does not do their work.

## Launching

1. Pick the roles from the argument (`designer`, `architect`, `auditor`), or all three without one.
2. The Audit is due when the open Issue titled `Audit log` has no `**Auditor: Audit <date>**` comment from the last 7 days.
3. In a cloud session, run the profile's setup command first; when it fails, launch nothing and report it.
4. Launch one at a time, waiting for each, in this order (the Designer can pass an Issue to the Architect, and the Auditor reads what both filed):
   - `dev-loop:designer`, then `dev-loop:architect`: `Daily run, as the daily-run skill describes.`, adding ` Include the weekly look.` when the Audit is due,
   - `dev-loop:auditor`, only when it is due: `Weekly Audit, as the daily-run skill describes.`
5. Report what each returned, and when the next Audit is due.

## The daily run of the Designer and the Architect

1. **List the work.** With nothing on any list and no weekly look asked for, end with `Nothing for the <Role> today.`:
   - the PRs merged in the last 7 days without a `**<Role> after-merge check` comment,
   - the open Issues in its Lane, and those in the Queue that need its Brief ("Lanes" in the run skill),
   - the Issues in `needs-info` where a person commented after its newest Brief or answer.
2. Hold an After-merge Check on each listed PR.
3. Write a Brief for each listed Issue, and move it on (below).
4. Answer each question with a `**<Role> answer**` comment that quotes it and answers in numbered points, leaving the labels alone. An answer that changes a Decision is a new Brief instead.
5. Take the weekly look when asked.

Each Brief and After-merge Check ends with `**Time:** <Xh Ym>`, from starting it to posting it, for the Auditor.

TODO: a routine paused for more than 7 days skips the PRs merged before that window; recording each run's time where the next run can read it would make "since the previous run" exact.

### Briefs

The formats are in the agent files. After posting one:
- **It adds something nobody decided** (its `Adds` line is not `None`): remove the Lane label, add `needs-info`, and end the Brief by asking the Issue's author (or the approvers the profile names, when an agent filed it) to put the Issue back in the Queue to approve, or to comment what to change.
- **Otherwise**: move it to the other Lane when it needs that Brief too, else back to the Queue.

**A Brief shows what it is about** when it asks for approval or changes what a user sees, so nobody has to build it to see it: screenshots of the current state on the default branch and a mock-up of the proposed one (the real screen changed in a throwaway script, nothing in the source edited, called a mock-up), or, for a change nothing shows, the command that shows the problem and what it prints. Upload each picture with the profile's Evidence command and link it on the `Shows` line. What cannot be shown says `Not shown: <why>`.

**Settled, not added.** An addition is settled, and needs no approval, only when a merged plan, accepted ADR or contract names it or prescribes exactly how things of its kind are made; the `Settled` line says where. In doubt, it is an addition. A new screen, a new design token, an external dependency no document names, and anything in infrastructure or the loop's own rules are always additions.

**Decisions and ADRs.** A Decision binds one Issue. A standard for the whole application is an ADR: a draft PR of its own, one file in the profile's ADR folder, whose description opens with `## Decision` saying in plain words what changes "from now on" and what stays the same. A human accepts it by merging; until then it binds nobody.

### After-merge Check

Judge the merge commit as Advice judges a head commit, read with the PR's Verdicts, Advice and Role Log entries (each Shortcut and "Noticed, not filed" line is a lead). A finding is anything in the role's area this PR shows is wrong now: a defect, a design or architecture problem, a test that proves less than it claims, a weakened check. File each the same day, then post `**<Role> after-merge check (<short sha>)**` on the PR listing what was filed, or `No findings:` and why.

### Weekly look

Once a week, after its daily work, each role looks at the product as a whole on the default branch, as its agent file says, over what merged since the previous Audit. It files what it finds, checks whether the Shortcuts in its area are worth an Issue now, corrects older Issues the week's decisions made stale (never their acceptance criteria: a stale criterion becomes a comment proposing new text), and proposes an ADR for a standard the week's findings call for. It runs the weekly checks the profile gives its role, if any.

### Filing

Findings with one cause become one Issue, listed under `## Findings`; before filing, check whether an open Issue already covers it. An Issue has `## Goal`, `## Findings` (each with the steps that reproduce it: who does what, in which state, on which commit, and what goes wrong), `## Solution direction` (what the role would change, and the alternative it turned down), `## Acceptance criteria` (each one a test can check) and `## Out of scope`, and ends with `Filed by the <Role>.`.

- **A Regression** (traced to a PR merged in the window and reproduced on the default branch's head) goes straight into the Queue: `bug` and `ready-for-agent`, assigned to the PR's author when the profile lists them as an Owner. It opens `Regression from #<PR>`, and its first criterion is that the steps no longer show it.
- **Everything else** gets only `needs-triage`, for a human to triage.

A finding met during a consult or Advice that the PR neither causes nor fixes is filed the same way, always `needs-triage`. When filing is refused, post the finding as a comment starting `**<Role> finding, not filed**` and say so.

## The Auditor's Audit

The Auditor judges how the work goes, never the product. Once a week:

1. Stop if today's Audit is already on the Audit log.
2. **Score the week** since the previous Audit: loop PRs merged, declined and stopped; first-time acceptance over the last 20 finished `ai/` PRs; Iterations and consults per PR; each role's time per Issue (median and mean, from the closing notes, Hand-offs and `**Time:**` lines); and what waits on a human (untriaged Issues, Briefs awaiting approval, PRs ready and not merged, open Audit advice). Use the profile's scorecard command when it has one.
3. **Weigh the Autonomy Level** by the guide in the run skill. When the figures call for another level, open one PR that changes only the profile's `**Level:**` line, with the figures in its description. A human merges or closes it.
4. **Trace** every Regression and every remark a person made on a PR in the window to the check that should have caught it first: the Brief, the Acceptance Check, the Verdict, the Advice, CI, the After-merge Check.
5. **Look for patterns**: one cause behind several findings, one check missing more than once, a "Noticed, not filed" that keeps coming back, a role whose time stands out, work that waits on one person. Check that every merged PR that added a `TODO: ` has a Role Log entry listing it.
6. **Follow up** its earlier advice: done, still open, or no longer happening (then close it, or ask the person who commented on it).
7. **File Audit advice** for what should change in a role, a check, the loop or a person's part, `needs-triage`, each opening with:

   ```markdown
   **Still happening:** last seen <date> (<link>)
   **Cost so far:** <agent time, Hand-offs or a person's time in the window>
   **The change:** <one sentence, and the files it touches>
   ```

   Only file what is still happening after the last fix of its cause; a risk with no incident is not advice. A change to a shared role is filed here too, naming the role and the line, for a human to carry to the plugin.
8. **Record the Audit** as one comment on the open `Audit log` Issue (create it if missing): `**Auditor: Audit <date>**`, the scorecard beside last week's, what it traced, the patterns, the advice filed, the level, and a `**Time:**` line.
