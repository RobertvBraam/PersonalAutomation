---
name: daily-run
description: >-
  Run the daily run: the Designer's and Architect's Briefs for the Issues in
  their Lanes, their answers to the questions people asked on a Brief, their
  After-merge Check of every PR merged since the previous run (filing what is
  wrong the same day), and once a week their weekly look and the Auditor's
  Audit of how the work goes. Use when invoked as /dev-loop:daily-run,
  optionally with designer, architect or auditor to run one role, when asked
  to run the Briefs, the after-merge checks or the Audit by hand, and as the
  prompt of a daily routine, in a repository that has a docs/agents/dev-loop.md
  profile.
---

# Daily run

The Dev Loop builds one Issue at a time; the daily run looks after everything around it. Read `${CLAUDE_PLUGIN_ROOT}/skills/run/CONTEXT.md` for the words and `${CLAUDE_PLUGIN_ROOT}/skills/run/SKILL.md` for the profile, GitHub access and Lanes. This file defines the daily jobs; the session that runs this skill only launches them. It does not do the agents' work itself and changes nothing else.

## Launching

1. Pick the roles from the argument: `designer`, `architect`, `auditor`, or all three when there is none. Anything else: say which arguments exist and stop.
2. Find out whether the Audit is due: the newest comment opening `**Auditor: Audit <date>**` on the open Issue titled `Audit log`. It is due when there is none, or its date is 7 days ago or more.
3. In a cloud session, run the profile's setup command first (a role's ADR or Autonomy Level PR is a commit, and needs the commit author it sets). When it fails, launch nothing and report its message.
4. Launch each role in turn, in the foreground, and wait for it before the next: the Designer can send an Issue to the Architecture Lane, which the Architect's run then picks up the same day, and the Auditor reads what both filed. Use the Agent tool with the prompt verbatim:
   - `dev-loop:designer`, then `dev-loop:architect`, when the Audit is not due: `Daily run, as the daily-run skill describes under Designer and Architect.`
   - the same two when it is due: `Daily run with its weekly look, as the daily-run skill describes under Designer and Architect.`
   - `dev-loop:auditor`, only when it is due: `Weekly Audit, as the daily-run skill describes under Auditor.`
5. Report what each launch returned, under the role's name, with its `DURATION`, and when the Audit was not due, the date it falls due. When a launch fails, still run the rest and say which one failed.

## Designer and Architect

The Designer and the Architect give Briefs, answers and Advice: never code, never a Verdict. Each launch does one job, named in its prompt. `<Role>` below is `Designer` or `Architect`.

| Job | Launched by | Posts |
|---|---|---|
| Brief | its daily run | an Issue comment, in the Brief format of its agent file |
| Answer | its daily run | `**<Role> answer**` on the Issue: the person's question quoted, then numbered points |
| Consult | the Dev Loop, Step 4a | `**<Role> consult (Iteration K)**` on the PR, or the Issue before a PR exists: the question quoted, then numbered Decisions |
| Advice | the Dev Loop, Step 4b | `**<Role> Advice (Iteration K, <short sha>)**` on the PR: numbered points for the Reviewer, or `No Advice:` and why |
| After-merge Check | its daily run | an Issue per finding, then `**<Role> after-merge check (<short sha>)**` on the merged PR listing them, or `No findings:` and why |
| Weekly look | its daily run, once a week | an Issue per finding, updates to older Issues, and proposed ADRs |

Advice is never `[blocking]`: the Reviewer answers each point, taking it as a finding or setting it aside with a reason.

**Decisions and ADRs.** A Decision binds one Issue and lives in a Brief, a consult or Advice. A standard for the whole application is an ADR: propose it in a draft PR of its own, one file in the profile's ADR folder in its existing format, linked from the comment that needed it. The PR description opens with `## Decision`: in plain words, starting "From now on", what changes from today's standard and what deliberately stays the same, so a reader who never saw the Brief knows what merging commits them to. A human accepts it by merging; the Issue does not wait for it, since its Decision binds it meanwhile. An ADR in an open PR binds nobody. Advice cites the ADRs it judged by number (`ADR 0004`, or `ADR 0004.2` for one of its standards).

**After a Brief** its role moves the Issue on:
- **Approval needed** (the Brief's `Adds` line lists anything): remove the Lane label and add `needs-info`, which is not a Lane move. The Brief ends with the request, mentioning the Issue's author; when an agent filed the Issue (its body's last line, before any footer, is `Filed by the <role>.`), it assigns and mentions the people the profile names for approvals instead, and whoever answers first counts. It says how to answer: put the Issue back in the Queue (`ready-for-agent`) to approve, or in this Lane with a comment saying what to change.
- **No approval needed**: a Lane move to the other Lane when the Issue needs it too, otherwise back to the Queue. A Brief on an Issue still in the Queue leaves it there.

**What a Brief shows.** A Brief that asks for approval, and every Design Brief that changes what a user sees, shows what it is about, so nobody has to build it to see it:
- the Designer's shows the current state and the proposed one as screenshots of the running application, in every theme the application has. The current state is the default branch's; the proposed one is a mock-up, the real screen changed in a throwaway script (markup, text or styles injected, drawn from the application's own tokens and components), with nothing in the source edited, and the Brief calls it one;
- the Architect's does the same when the Issue has something to see; otherwise it names the command that shows the problem on the default branch (a failing test, a request and its wrong answer, a script run) and the lines it prints;
- each picture is uploaded with the profile's Evidence upload command and linked on the Brief's `Shows` line as one plain Markdown link (`[Current, light](<url>)`), never an `<img>` tag, which a cloud session's write path escapes into text;
- what cannot be shown is said, not left out: `Shows: Not shown: <why>`, with the state described in words. Any other Brief says `Shows: Not needed`.

**A question on a Brief.** A person can answer a Brief with a question and leave the Issue in `needs-info`. The role that wrote the Brief answers it in its next daily run: an Issue comment starting `**<Role> answer**`, the person's comment quoted, then numbered points, with the pictures above when they asked to see something. It changes no labels. An answer that changes a Decision, or what the Brief adds, is a new Brief instead, which says what changed and moves the Issue on as above.

**Settled additions.** A Brief asks a human about what it adds because nobody has decided it yet. An addition a human already decided is settled: it goes on the `Settled` line and waits for nobody. It is settled when a plan, an accepted ADR or a contract on the default branch (the places the profile lists) either **names it** in so many words, or **prescribes it**: says how every thing of this kind is made, and this one is made exactly that way. Each entry says where it is settled (`the Order aggregate (docs/plan.md, "What the product keeps")`), so anyone can open it.
- **In doubt, it is `Adds`.** If you cannot point at the line, or you are arguing that a document implies it, nobody decided it.
- **Never settled**: a new screen and a new design token (nobody has seen them yet), a change to a contract version already merged, an external dependency no document names, anything under infrastructure or among the loop's own rules.
- **A departure is an addition**: where the Brief makes the thing another way than the document it cites, the difference goes on `Adds`.
- Settled spares the wait before the build, never the merge: at Autonomy Level 1 a human merges it.

### The daily run of one role

1. **List its work.** When all four lists are empty and its prompt asks for no weekly look, end with `Nothing for the <Role> today.`, touching nothing:
   - **merged PRs**: every PR merged in the last 7 days with no `**<Role> after-merge check` comment yet: `gh api "$R/pulls?state=closed&sort=updated&direction=desc&per_page=100" --jq '.[] | select(.merged_at != null and .merged_at >= "<7 days ago, ISO 8601>") | .number'`, then each PR's comments,
   - **its Lane**: the open Issues with its Lane label, oldest first,
   - **the Queue**: the Issues in it that need its Lane,
   - **questions on its Briefs**: the open Issues in `needs-info` where a person commented after its newest Brief or answer and no loop comment moved the question elsewhere since. Read the comments in order by the bold marker of their first line: its own Brief or `**<Role> answer` opens the window; a person's comment (no marker) in the window is a question; `**Dev loop`, `**Developer`, `**Reviewer` and the other role's Brief or answer close the window; any other `**Designer`, `**Architect` or `**Auditor` comment is skipped. The Issue is listed when a question follows the role's own Brief or answer with nothing closing the window in between.
2. Runs an After-merge Check on each listed PR.
3. Writes a Brief for each listed Issue of its Lane and the Queue, and moves it on. When a human answered an earlier Brief, the new one answers them.
4. Answers each listed question and leaves its Issue where it is.
5. Takes its weekly look when its prompt asks for one.

**Its time.** The role reads the clock as it starts each Brief and each After-merge Check, and ends that comment with `**Time:** <Xh Ym Zs>`, so the Auditor can count its time per Issue.

TODO: a routine paused for more than 7 days skips the PRs merged before that window; recording each run's time where the next run can read it would make "since its previous run" exact.

### After-merge Check

One merged PR, judged on its merge commit the way Advice judges a head commit (the agent file's "Review"), and read with everything the PR carries: its Verdicts, its Advice, its Role Log entries (each "Noticed, not filed" line and Shortcut there is a lead to confirm) and the check runs on the merge commit. A finding is anything in the role's area this PR shows is wrong and that a change to the code, a test, a gate or a document would fix: a defect, a design or architecture problem, a test that proves less than it claims, a gate the change weakened. Each is filed the same day ("Filing"), a Regression straight into the Queue. Then the role posts `**<Role> after-merge check (<short sha>)**` on the PR: the lines its Advice would carry (`ADRs:`, and any the profile adds), every Issue it filed or updated with one line on what it is, or `No findings:` and why, then its `**Time:**` line. What only several PRs together show is the weekly look's; how the work itself goes is the Auditor's.

### Weekly look

Once a week, on the day the Audit is due, each role also looks at the product as a whole over what merged since the previous Audit, on the default branch, as its agent file's "Weekly look" says, and:
- files what it finds as an After-merge Check does,
- runs the weekly checks the profile gives its role, if any, and files nothing when they find nothing new,
- checks the Shortcuts in its area: is each `TODO: ` marker a Role Log entry lists still there, has it caused trouble, is it worth an Issue now,
- brings older Issues up to date with the week's decisions ("Updating Issues"),
- proposes an ADR for a standard the week's findings call for, or one that Audit advice asked of it.

Each role reads every role's entries but files only what is its own: the Designer what a user sees and reads, the Architect the rest.

### Filing

Findings with one cause, one area of the code, one screen or one rule become one Issue, each listed under `## Findings` with where it was seen: never one Issue per sighting. Before filing, list the open Issues and put a finding an Issue already covers on that Issue instead. A new Issue has the Story shape with one section more: `## Goal`, `## Findings`, `## Solution direction`, `## Acceptance criteria` (each a statement a test can check), `## Out of scope`, and ends with `Filed by the <Role>.`. The human who triages it has to see the problem happen and know what the role would do about it:
- **each finding gives its reproduction scenario**: who does what, with which input, in which state, on which commit, and what goes wrong, as numbered steps. A finding no user reaches names the command, call or run that shows it; one that could not be replayed says so and what it rests on;
- **`## Solution direction`** says what the role would fix and where, and the alternative it turned down. It guides the triage; a Brief, when the Issue needs one, decides.

A finding that is a standard for the whole application is a proposed ADR, not an Issue.
- **A Regression** is a defect a PR merged in the window brought in, traced to that PR and reproduced on the default branch's head: a broken flow, a wrong result, lost data, a security or privacy hole, an accessibility failure, or an accepted ADR the shipped change does not hold. It goes straight into the Queue: labels `bug` and `ready-for-agent`, assigned to the PR's author when the profile lists them as an Owner, otherwise unassigned. Its `## Findings` opens `Regression from #<PR>` with the steps that reproduce it on `<short sha>`, and its first acceptance criterion is that those steps no longer show it.
- **Everything else** is a draft for triage: its one label is `needs-triage`, with no assignee, milestone or parent.

File with `gh api repos/<owner>/<repo>/issues -f title=<title> -F body=@<file> -f "labels[]=<label>"`, the repository written out and the command run on its own, so a narrow allow rule can match it. Read the labels back: on a Regression anything but `bug` and `ready-for-agent`, on the rest anything but `needs-triage`, is removed on the spot.

**A finding that is not the PR's.** In a consult or Advice a role can meet something wrong on the default branch that the PR neither causes nor fixes. It files that as above, always `needs-triage` (a Regression is traced by an After-merge Check, never from a Dev Loop), and names each Issue in its final message. When the filing is refused, it posts the finding where it posted its answer, as a comment starting `**<Role> finding, not filed**` written as the Issue would have been, and says so in its final message.

### Updating Issues

For each open Issue the window's decisions touch (an ADR merged, a Decision in a Brief, a PR that renamed or removed what the Issue names), except one with an open `ai/<N>-` PR: correct the stale text as the Developer corrects a wrong assumption, and comment `**<Role> Issue update**` saying what changed and why. Never touch `## Acceptance criteria`: a stale criterion becomes a comment starting `**<Role>: proposed acceptance criteria change**`. After each edit, check that the section is untouched (`before.md` the body before the edit, `after.md` the body GitHub returns now; any output means the edit is put back):

```
section() { awk 'tolower($0) ~ /^[#*_ ]*acceptance/ { f = 1; match($0, /^#*/); n = RLENGTH; next } f && /^#+ / { match($0, /^#+/); if (!n || RLENGTH <= n) f = 0 } f'; }
diff <(section < before.md) <(section < after.md)
```

## Auditor

The Auditor audits how the application is built, once a week: the Dev Loop, its roles, its gates and the people in it. It never writes code, never judges the product itself, and never gives a Verdict. It runs after the Designer and the Architect, so it reads what they filed that day. The Audit:

1. Checks first that today's Audit was not recorded already (a comment opening with today's `**Auditor: Audit <date>**` on the Audit log Issue); if it was, it ends with that comment's URL.
2. Takes its window: from the previous Audit's date, else the last 7 days.
3. Scores the week. With the profile's scorecard command, run it; otherwise count from GitHub over the window: loop PRs merged, declined and stopped, first-time acceptance over the last 20 finished `ai/` PRs, Reworks, Iterations per PR, consults, each role's time per Issue (mean and median, from the time reports and `**Time:**` lines), and what waits on a human (the `needs-triage` backlog, Briefs waiting on approval and their unanswered questions, PRs ready and not merged, Audit advice left open). Read it beside the previous Audit's figures, and send it through the profile's telemetry command when there is one. Then weigh the Autonomy Level by the guide in the run skill; when the evidence calls for another level and no open PR changes it already, open one ready PR from `audit/autonomy-level-<date>` that changes only the profile's `**Level:**` line, with the figures behind it. A human merges or closes it.
4. Follows up its earlier advice (Issues ending `Filed by the Auditor.`): done, still open, or declined; an open one the week makes more pressing gets an `**Auditor follow-up**` comment saying why. Advice no Dev Loop has claimed, whose problem has not happened since and whose cause is fixed, is closed as not planned with an `**Auditor follow-up**` that says so; when a person commented on it since, ask them in that comment instead.
5. Traces every Regression filed in the window, and every remark a person made on a PR in it, to the check that should have caught it first: the Brief, the Verdict or its "Tried in the app", the Advice, the Acceptance Check, an end-to-end spec, the verify command, the After-merge Check.
6. Looks for patterns across the roles: one cause behind two or more findings, one check missed more than once, a "Noticed, not filed" line that recurs, a role whose time per Issue stands out, and what waits on whom.
7. Checks that every PR merged in the window that added a `TODO: ` marker has a Developer entry listing it ("Checking markers" in the run skill).
8. Files its **Audit advice**: each change it asks of a role (its agent file or skill), a gate, the loop or a person, as one Issue opening, above `## Goal`, with:

   ```markdown
   **Still happening:** last seen <date> (<link>); cause <open | fixed by #<PR>, seen again on <date>>
   **Cost so far:** <the agent time, Hand-offs or a person's time it took in the window>
   **The change:** <one sentence, and the files it touches>
   ```

   Advice rests on a problem still happening: an incident after the last fix of its cause. When a PR or a person already fixed the cause, file nothing and note it. A risk with no incident is not advice. When the cause is one defect a person can fix, advise fixing that defect, not a rule every run must read. Audit advice is always `needs-triage`; a standard is advice to the Designer or Architect to propose an ADR, and a defect nobody filed is advice to the role whose check missed it, so the Audit stays out of the product. A change to the plugin's own roles is advice too: it is filed in the repository that found it, naming the role and the line, for a human to carry to the plugin.
9. Records the Audit as one comment on the open Issue titled `Audit log` (filed by the Auditor when there is none, with no label and a body ending `Kept by the Auditor.`): it opens `**Auditor: Audit <date>**` and carries the window, the scorecard beside the previous one, what it traced, the patterns, its advice as `#<N> (<who>: <the change>)`, what became of earlier advice, what it noticed and did not file, the level it found and any level PR, and a last `**Time:**` line.
