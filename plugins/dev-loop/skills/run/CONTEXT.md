# Dev Loop

How agents deliver work to a repository: one Issue in, one merged PR out. At first a human decides whether each PR merges; the loop earns the right to merge on its own as it proves it can be trusted. This is the language of building a product, kept apart from the product's own language (its `CONTEXT.md`). Every repository that runs the loop uses these words with these meanings; what differs between repositories (commands, paths, people) is in its profile.

## Language

### Roles

**Owner**:
The human a Dev Loop runs for. The loop's schedule is theirs, and while the Autonomy Level requires it, they accept or decline what it delivers. A Dev Loop without an Owner takes only unassigned Issues, and says so.
_Avoid_: user, operator

**Orchestrator**:
The session running one Dev Loop. It selects and claims the Issue, launches the agents, relays their work through the PR, and decides when the loop is finished. It never writes product code.
_Avoid_: runner, controller, manager

**Developer**:
The agent that implements the Issue, following any Brief, and answers review findings. The only role that changes code. Takes part in every Dev Loop.
_Avoid_: coder, implementer

**Reviewer**:
The agent that validates the Developer's work: does the PR do what the Issue, and any Brief, intended. It reads the change and also tries it in the running application the way a user would. The only role that gives a Verdict. Never changes code. Takes part in every Dev Loop.
_Avoid_: code reviewer, checker

**Designer**:
The agent that answers for what a user sees and reads: visuals, copy, translations and accessibility. It writes Design Briefs, answers the Developer's design questions, gives Advice, holds an After-merge Check on every merged PR in its daily run and once a week takes a look at the product as a whole. It never writes code, and joins a Dev Loop only for a new component or a non-standard visual change.
_Avoid_: UX reviewer, design reviewer

**Architect**:
The agent that answers for code structure, tests and architecture. It works like the Designer, with the same daily run, and joins a Dev Loop only for technical or architectural changes. It never writes code.
_Avoid_: tech lead, senior reviewer

**Auditor**:
The agent that audits how the application is built, once a week: the Dev Loop, its roles, its gates and the people in it. It holds the Audit and gives Audit advice, and never judges the product itself, writes code or gives a Verdict.
_Avoid_: reviewer, QA, process owner

### Planning

**Milestone**:
One business outcome, bigger than one feature, named `V<N>: <outcome>`. A person closes it.
_Avoid_: release, sprint, version

**Epic**:
One feature someone can be shown working, bigger than one Story, titled `[Epic] <name>`. It names its Demo and its E2E flows before work starts and is done when its last Story closes. Its Stories are native sub-issues, ordered by native "blocked by" links.
_Avoid_: theme, initiative, project

**Story**:
One slice of work that one PR delivers whole: the Issue a Dev Loop takes.
_Avoid_: task (a task is one line of a Story), ticket

**Demo**:
The three to five steps a person clicks through to see an Epic work.
_Avoid_: acceptance criteria (those are a Story's)

**E2E flow**:
A business flow an Epic names before work starts for the end-to-end suite to walk: something a user does that the product is worth nothing without. Two or three per Epic at most, and they are the only end-to-end tests its Stories add: a Story that delivers one extends that flow's spec.
_Avoid_: e2e test, coverage

### Flow

**Dev Loop**:
One run that takes one Issue from the Queue to a merged PR, or stops and hands the Issue to a human. Below the Autonomy Level that lets it merge, a run ends at a PR waiting for a human.
_Avoid_: agent loop, task picker, pipeline

**Profile**:
The repository's `docs/agents/dev-loop.md`: its Autonomy Level, its people, its commands, its areas and the files that are the loop's own rules. Every role reads it first; where a role's instructions name a command or a path by its purpose, the profile gives the real one.
_Avoid_: config, settings

**Autonomy Level**:
How much of the Dev Loop's work merges without a human, stated on the profile's `**Level:**` line. A human sets it; the Auditor proposes a new one when first-time acceptance shows the loop can be trusted with more, or that the trust was broken.
_Avoid_: trust level, permission level

**Queue**:
The open Issues labelled `ready-for-agent`. Being in the Queue is what makes an Issue eligible; nothing else does. An Issue assigned to someone goes only to that Owner's Dev Loop; an unassigned one goes to whichever Dev Loop claims it first.
_Avoid_: backlog, todo list

**Lane**:
The Issues that wait for one role, set by a label: the Queue (`ready-for-agent`) for the Developer, Design (`needs-design`) for the Designer, Architecture (`needs-architecture`) for the Architect. An Issue moves between Lanes at most three times before a Hand-off to a human.
_Avoid_: swimlane, stage

**Claim**:
Taking an Issue out of the Queue for one Dev Loop, before any work starts: posting a claim comment, removing `ready-for-agent` and assigning the loop's Owner. When two loops claim at once, the earliest claim comment wins and the other backs off.
_Avoid_: lock, reservation

**Stalled claim**:
A Claim whose run died without a word: more than 12 hours old, its Issue in no Lane and not waiting on a human, with nothing posted since by the run and no push to a loop PR. The next Dev Loop gives it a Hand-off, so a person sees it.
_Avoid_: dead claim, orphaned Issue

**Hand-off**:
The comment a Dev Loop leaves when it stops without approval. It restates the Issue's goal, what it should deliver and what is done, then says why it stopped, what it needs to continue, and where the work stands.
_Avoid_: failure, abort

**Resume**:
A Dev Loop picking up an Issue that already has a branch or a PR behind it. It reads the latest Hand-off and checks each thing it said was needed. When all of them are there, it continues from where the work stands; when any is missing, it says which, hands the Issue back to a human, and spends no Iteration.
_Avoid_: retry, restart

**Follow-up Issue**:
The Issue a Developer files for the rest of an Issue #N that holds more than one logical change, so that every PR closes exactly one Issue. It is blocked by #N and carries the acceptance criteria of #N that the PR does not deliver, word for word, and #N's Briefs.
_Avoid_: stacked PR, phase

**Iteration**:
One Developer pass on the PR followed by the Reviewer's Verdict on its head commit. A Dev Loop runs a capped number of them.
_Avoid_: round

**Verdict**:
The Reviewer's single PR comment on one commit: `APPROVE` or `CHANGES_REQUESTED`. It counts only for the commit it names, and the commits after it that add nothing but Role Log entries.
_Avoid_: approval, review (a Verdict is a comment, not a GitHub review)

**Advice**:
The Designer's or Architect's input on a PR, addressed to the Reviewer before the merge. It informs the Verdict but is not one, and never holds a PR back.
_Avoid_: verdict, sign-off

**After-merge Check**:
The Designer's or Architect's look, in its daily run, at one PR merged since its last run. It files each thing that PR shows is wrong as an Issue the same day, a Regression straight into the Queue.
_Avoid_: post-mortem

**Weekly look**:
The Designer's or Architect's look, once a week in its daily run, at the product as a whole: what no After-merge Check sees one PR at a time.
_Avoid_: Audit (that is the Auditor's), sweep

**Regression**:
A defect a recently merged PR brought in, traced to that PR and reproduced on the default branch. The one kind of work an agent puts in the Queue without a human: labelled `bug`, it is taken before new work.
_Avoid_: incident

### Guidance

**Design Brief**:
The Designer's plan for an Issue's user-facing side, written on the Issue before the Developer starts: the states, the layout, the copy in every language, and the components to reuse. It needs a human's approval when it adds a screen, a component or a design token that is not a Settled Addition.
_Avoid_: mockup, spec, design doc

**Technical Brief**:
The Architect's plan for an Issue, written on the Issue before the Developer starts: the aggregate, use case, ports and adapters involved, the telemetry, where the Acceptance Check lives, and whether an ADR is needed. It needs a human's approval when it adds a port, an adapter, a project, an aggregate or an external dependency, or changes a public contract, and that addition is not a Settled Addition.
_Avoid_: tech design, implementation plan

**Settled Addition**:
Something a Brief adds that a human already decided: a merged plan, ADR or contract names it, or prescribes how every thing of its kind is made. It goes on the Brief's `Settled` line with the place that settles it, and the Brief does not wait for approval over it. A new screen and a new design token are never one.
_Avoid_: pre-approved, exempt

**Decision**:
A choice about how one Issue is built, made and recorded on that Issue or its PR, usually in a Brief. It binds that work only.
_Avoid_: ADR (an ADR binds the whole application)

**ADR**:
A standard for the whole application, about design or architecture ("from now on, ..."). The Designer or Architect proposes one in a PR, and it is accepted when a human merges it. Agents never edit an accepted one.
_Avoid_: guideline, principle

**Audit**:
The Auditor's weekly assessment of how the application is built: where findings are caught, where each role's time goes, what waits on whom. The changes it asks for are its Audit advice, each an Issue for a human to triage. It is recorded as a comment on the Audit log Issue.
_Avoid_: health check, sweep

**Shortcut**:
A deliberate compromise a role accepts to deliver now, marked `TODO: ` in the code and recorded with its reason in that role's Role Log.
_Avoid_: tech debt, hack

**Role Log**:
A role's append-only record in the repository (`docs/agents/logs/<role>/`): the Shortcuts it accepted and the problems it noticed but did not file. Each entry is one file and lands in the PR it is about.
_Avoid_: journal, notes

### Proof

**Acceptance Check**:
The executable proof that an Issue is done, written before any implementation: a test that fails without the change and passes with it, at the cheapest level that can prove it. For an improvement Issue it is a measurement with a Baseline and a target.
_Avoid_: acceptance test, smoke test

**Red Commit**:
The first commit of a Dev Loop's PR, adding only the Acceptance Check, on which that check fails.
_Avoid_: failing commit, test commit

**Baseline**:
The value of an improvement Issue's measurement on the default branch, before the change.
_Avoid_: before value

**Evidence**:
The screenshots and recordings in a Dev Loop's PR that show the Acceptance Check and the change running. The PR text and the tests are the permanent record.
_Avoid_: attachments, artifacts

### Outcome

**First-time acceptance**:
The share of a Dev Loop's PRs that merge without a Rework. The measure the Auditor weighs the Autonomy Level on.
_Avoid_: success rate

**Rework**:
A human's "Request changes" review on a Dev Loop's PR, or a human's comment on it after it was marked ready that a commit beyond Role Log entries then answered. It sends the PR back for another Iteration.
_Avoid_: rejection

**Decline**:
A human closing a Dev Loop's PR without merging it because it is the wrong change. The Issue leaves the Queue.
_Avoid_: reject, abandon
