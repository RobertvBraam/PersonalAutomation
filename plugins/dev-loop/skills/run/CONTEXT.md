# Dev Loop

How agents deliver work to a repository: one Issue in, one merged PR out. A human decides whether each PR merges until the loop has shown it can be trusted with more. These words mean the same in every repository that runs the loop, and are kept apart from the product's own language.

## Roles

**Owner**: the human a Dev Loop runs for (`$LOOP_OWNER`). A loop without one takes only unassigned Issues.

**Orchestrator**: the session running one Dev Loop. It claims the Issue, launches the agents and decides when the run ends. It never writes product code.

**Developer**: implements the Issue and answers review findings. The only role that changes code.

**Reviewer**: checks that the PR does what the Issue intended, by reading it and by trying it the way a user would. The only role that gives a Verdict.

**Designer**: answers for what a user sees and reads: visuals, copy, translations, accessibility. Writes Design Briefs, answers design questions, gives Advice, checks merged PRs. Never writes code.

**Architect**: answers for code structure, tests and architecture, the same way the Designer does for design. Never writes code.

**Auditor**: once a week, judges how the work goes (the loop, its checks and the people in it), never the product itself.

## Planning

**Epic**: one feature someone can be shown working, bigger than one Story, titled `[Epic] <name>`. Its Stories are sub-issues. It names its E2E flows before work starts.

**Story**: one slice of work that one PR delivers whole. The Issue a Dev Loop takes.

**E2E flow**: a business flow an Epic names for the end-to-end suite: something a user does that the product is worth nothing without. Two or three per Epic at most, and the only end-to-end tests its Stories add.

## Flow

**Profile**: the repository's `docs/agents/dev-loop.md`: its Autonomy Level, people, commands, areas and the loop's own rules. Every role reads it first.

**Autonomy Level**: how much of the loop's work merges without a human, from 0 (none) to 2 (all but changes to the loop's own rules). A human sets it; the Auditor may propose another.

**Queue**: the open Issues labelled `ready-for-agent`. Nothing else makes an Issue eligible.

**Lane**: the Issues waiting for one role, by label: the Queue for the Developer, `needs-design` for the Designer, `needs-architecture` for the Architect.

**Claim**: taking an Issue out of the Queue for one run, with a claim comment. When two runs claim at once, the earliest comment wins.

**Iteration**: one Developer pass followed by the Reviewer's Verdict on the new head. A run has at most four.

**Verdict**: the Reviewer's one PR comment on one commit: `APPROVE` or `CHANGES_REQUESTED`.

**Advice**: the Designer's or Architect's input to the Reviewer on a PR. It informs the Verdict and never blocks.

**Hand-off**: the comment a run leaves when it stops without approval: the goal, what is done, why it stopped and what it needs.

**Resume**: a later run continuing from a Hand-off once everything it asked for is there.

**Rework**: a human asking for changes on a loop PR. The next run takes it before new work.

**Decline**: a human closing a loop PR without merging it. The Issue leaves the Queue.

**Follow-up Issue**: the rest of an Issue that held more than one change, filed by the Developer so every PR closes exactly one Issue.

**Regression**: a defect a recently merged PR brought in, traced to that PR and reproduced on the default branch. The one kind of work an agent puts in the Queue without a human.

**After-merge Check**: the Designer's or Architect's look at a PR after it merged, filing what it shows is wrong.

**Weekly look**: the Designer's or Architect's look at the product as a whole, once a week.

## Guidance

**Design Brief**, **Technical Brief**: the Designer's or Architect's plan for an Issue, written before the build. It needs a human's approval when it adds something nobody decided yet.

**Settled Addition**: something a Brief adds that a merged plan, ADR or contract already names or prescribes, so it needs no approval. A new screen or design token never is one.

**Decision**: a choice about how one Issue is built, recorded on that Issue or its PR. It binds that work only.

**ADR**: a standard for the whole application, proposed in a PR and accepted when a human merges it.

**Shortcut**: a deliberate compromise to deliver now, marked `TODO: ` in the code and listed in the Role Log.

**Role Log**: a role's entries in `docs/agents/logs/<role>/`: the Shortcuts it accepted and the problems it noticed but did not file.

## Proof

**Acceptance Check**: the test that proves an Issue is done, written before the implementation, at the cheapest level that can prove it. For an improvement it is a measurement with a Baseline and a target.

**Red Commit**: the PR's first commit, holding only the Acceptance Check, on which it fails.

**Baseline**: an improvement's measurement on the default branch, before the change.

**Evidence**: the screenshots and recordings in a PR that show the change working.

**First-time acceptance**: the share of loop PRs that merge without a Rework. What the Autonomy Level is weighed on.
