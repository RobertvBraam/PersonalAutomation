# dev-loop

The roles that build software in every repository, and the skills that run them. One Issue in, one merged PR out: a Developer builds it test first, a Reviewer proves it and tries it, a Designer and an Architect plan and advise, and once a week an Auditor asks how the work itself goes. The roles are the same everywhere. What differs between repositories (commands, paths, people) lives in each repository's **profile**, `docs/agents/dev-loop.md`.

## What is in it

| Part | Invoked as | What it does |
|---|---|---|
| `agents/developer.md` | `dev-loop:developer` | Implements the Issue, Red Commit first, and answers review findings. The only role that changes code |
| `agents/reviewer.md` | `dev-loop:reviewer` | Re-runs the Acceptance Check, tries the change in the running application, gives the Verdict |
| `agents/designer.md` | `dev-loop:designer` | Design Briefs, consults, Advice, after-merge checks and a weekly look: what a user sees and reads |
| `agents/architect.md` | `dev-loop:architect` | Technical Briefs, consults, Advice, after-merge checks and a weekly look: code structure, tests, architecture |
| `agents/auditor.md` | `dev-loop:auditor` | The weekly Audit of the loop, its gates and the people in it |
| `skills/run/` | `/dev-loop:run` | One Dev Loop run, as the Orchestrator. `CONTEXT.md` beside it is the loop's glossary |
| `skills/daily-run/` | `/dev-loop:daily-run` | The daily jobs of the Designer, the Architect and the Auditor |
| `scripts/gh-all.sh` | | Reads a GitHub list page by page, where `gh api --paginate` breaks in cloud sessions |

The practices the roles hold come from `WAYS-OF-WORKING.md`: domain-driven design with ports and adapters, the cheapest test that proves a change and end-to-end tests only for critical flows, OpenTelemetry from the first release, fail hard, security first, no AI attribution and no dashes as punctuation.

## Using it in a repository

1. **Enable the plugin for local sessions** in the repository's `.claude/settings.json`:

   ```json
   {
     "extraKnownMarketplaces": {
       "personal-automation": {
         "source": { "source": "github", "repo": "RobertvBraam/PersonalAutomation" }
       }
     },
     "enabledPlugins": { "dev-loop@personal-automation": true }
   }
   ```

   Each clone installs it once, after trusting the folder: `claude plugin install dev-loop@personal-automation --scope project`.
2. **Enable it for cloud sessions** on the account: add the marketplace and the plugin at claude.ai, Customize, Plugins. A cloud session does not read `extraKnownMarketplaces` from a repository, so step 1 alone does not reach the scheduled routines.
3. **Write the profile**, `docs/agents/dev-loop.md`, from the template below, and list it in the repository's `CLAUDE.md`.
4. **Create the labels**: `ready-for-agent`, `needs-info`, `needs-triage`, `needs-design`, `needs-architecture`, `bug`.
5. **Schedule the routines**: `/dev-loop:run` as often as the Owner wants work picked up (with `LOOP_OWNER` set in the environment), and `/dev-loop:daily-run` once a day.

A repository keeps no copy of a role. A rule that is true of one repository goes into its profile or its `CLAUDE.md`; a change to a role is a PR here, and every repository gets it.

## The profile

Every role reads it first. A section marked optional can be left out; the step that needs it is then skipped and says so. Anything else that is missing stops the run with a message naming it.

````markdown
# Dev loop profile

**Level:** 0

The Autonomy Level (`skills/run/SKILL.md`, "Autonomy Level" in the dev-loop plugin). A human changes it in a PR of its own; the Auditor may open that PR.

## Repository

- GitHub: `<owner>/<repo>`, default branch `<branch>`
- Owners: the logins whose Dev Loops run here
- Approvals: the logins a Brief asks when an agent filed the Issue
- Plans, ADRs and contracts that can settle an addition: `<paths>`; accepted ADRs in `<folder>`, in the format of `<its README>`
- Infrastructure: `<path>`, planned by `<command>` and applied only by CI after a merge

## Commands

| Need | Command |
|---|---|
| Set up a cloud session (commit author, toolchain, packages) | |
| Install in a fresh worktree | |
| Verify a change (every check the diff needs) | |
| Unit tests of one area | |
| One end-to-end spec | |
| Run the application on given ports, and its health checks | |
| Claim an Issue (optional: prints the run's ports) | |
| Mutation check on the changed lines (optional) | |
| Screenshots of a state (optional) | |
| Upload Evidence and print its URL (optional) | |
| Check a PR out and try it (optional) | |
| List stalled claims (optional) | |
| Weekly scorecard (optional) | |
| Send loop telemetry (optional) | |
| Local telemetry collector, and how to query it (optional) | |

## Areas

- UI paths: `<paths that render what a user sees>`
- Design tokens and components: `<paths>`, documented in `<where a new token is described>`
- Viewports and themes: `<for example 390x844, light and dark>`
- Languages: `<the catalogues the copy lives in>`
- Browser for the Reviewer: `<the MCP server, and a second one for a flow with two users>`
- Stubs for paid or external services: `<how to stub each>`
- End-to-end flows: `<where the specs live>`

## The loop's own rules

The files a human merges at every Autonomy Level: this profile, `.claude/**`, `.github/workflows/**`, the verify script, and `<anything else>`.

## Checks per role (optional)

| Check | Role | When | Line it adds to Advice |
|---|---|---|---|
| `<command>` | Designer or Architect | Advice, after-merge, weekly | `<Line:>` |
````

## Changing a role

Change it here, in a PR, and say in the description which repositories it reaches. Bump `version` in `.claude-plugin/plugin.json` so installed copies update. The Auditor of any repository may file advice about a role; a human carries it here.
