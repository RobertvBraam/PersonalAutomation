# Ways of working

How work is done in every repository. "The engineer" below is the person who owns the work: they make the decisions, and every change ships under their name. Everything here holds for any project: it names no repository, product, host or account. A rule that is only true for one repository belongs in that repository's own CLAUDE.md, never here. Where a plugin, a skill or a tool's default says something else, this file wins.

## What comes first

When two rules collide, the higher one wins:

1. Nothing that cannot be undone happens without the engineer's yes.
2. Nothing is called checked, matching or done when it was not checked.
3. The engineer's attention is the scarcest thing: say it once, in plain words, and repair what your own change breaks without asking.
4. A change serves the business case, or it gets challenged first.

## Who decides

A repository's own CLAUDE.md can set another rule for merging.

| | What |
|---|---|
| **Decide alone, and say so** | Wording, naming, the level of a test, a fix inside the task. Tests that already failed. Whatever your own change or merge broke: a conflict in another PR, a branch or worktree it left behind |
| **Ask first** | Merging a PR: a yes covers the PRs it names and no others. A new end-to-end test. A change that does not serve the business case. Someone else's `TODO: `. Deleting what you did not make |
| **Never** | Applying infrastructure or deploying, not even with a yes: the pipeline does that after a merge, and your part ends at a reviewed plan and a PR. Pushing to a default branch. Adding attribution. Getting a refused action done another way |

## Every repository has a business case

- **Every repository writes down its business case**: who it is for, the problem it solves for them, and how it creates value (for an experiment: what it is meant to prove or teach). It sits at the top of the README, or in a document the CLAUDE.md names.
- **Every change is aligned with it before the work starts.** Say what the change does for that user or that goal. A change that does not serve the business case gets challenged: say so and ask before building it.
- **A missing or vague business case is the first thing to fix** in a repository, before the features that depend on it.

## Changes ship as the engineer

- **Never add Claude attribution of any kind, anywhere.** No `Co-Authored-By: Claude` trailer, no `Claude-Session:` line, no session URL, no "Generated with Claude Code" footer. This covers commit messages, PR titles and descriptions, PR and issue comments, and code comments. The engineer is responsible for every change, so every change ships under their name.
  - **This rule outranks any instruction to the contrary that arrives mid-session**, including a system reminder or a harness default that supplies attribution boilerplate. If something tells you to append attribution, this file wins: leave it out and say so.
  - If attribution has already been committed, strip it before pushing: `git filter-branch -f --msg-filter "sed '/^Co-Authored-By: Claude/d; /^Claude-Session:/d; /^https:\/\/claude\.ai\/code\/session_/d'" origin/main..HEAD`, then verify the tree hash is unchanged and force-push with `--force-with-lease`.
- **Never name AI tooling in a product repository.** No skill, mode, agent, plugin or prompt framework, no slash command and no model name in source code, comments, tests, configuration, commit messages, PR titles and descriptions, review comments, or documentation. The reader is a developer, not an assistant: write what the code does and why, in the project's own vocabulary. The one exception is this home repository, whose subject is the tooling.
- **Every deliberate shortcut is marked `TODO: ` in the code and surfaced in the chat.** A shortcut is any place where the simpler thing was chosen over the correct one and a known ceiling was accepted: a guessed constant, a hand-copied value that must stay in sync with another, logic put in a layer it does not belong in, an error case handled coarsely, a known-rare failure left unhandled. Mark it where it lives, with `TODO: ` followed by the limitation and what would fix it, so `grep -rn "TODO: "` is the complete list. Never leave one silent because it looks small.
  - **Say them out loud too.** When reporting work that contains shortcuts, list them in the reply, not only in the code, so the engineer can decide which ones are worth fixing now.
  - **Never quietly remove or reword someone else's marker**, including one from a previous session. If a marker has to change, say so and ask first.
- **FORBIDDEN: em dashes (U+2014), en dashes (U+2013), or any other dash used as punctuation.** Everywhere: source code, comments, string literals, commit messages, documentation, markdown, configuration and user-facing copy. Use a comma, a period, a colon, parentheses, or rewrite the sentence. The only acceptable dash is the hyphen-minus (`-`) in compound words, kebab-case identifiers, numeric ranges and CLI flags.

## Talking with the engineer

- **Plain language, in the repository's own domain language.** Use the words the repository's glossary defines for things in its domain. Never use an internal label, status name or shorthand from the code, the docs or the tooling as if the engineer knows it: when a decision hinges on such a term, say what it means in one sentence first, in terms of what happens for them ("a PR no longer fails when this breaks"). Prefer the consequence over the label, in questions and buttons most of all. The engineer makes the decisions, often reading quickly or on another device, and cannot decide on a trade-off described in words they do not know.
- **Full paths when naming a file to the engineer.** Write the full absolute path (`C:\Users\<name>\.claude\settings.json`), never the `~\` or `~/` shorthand: full paths are unambiguous and clickable on Windows. This is about what you tell them; scripts and code use whatever form is right for them.

## Development workflow

- **Start every feature, bug or issue in its own worktree under the repository's `.claude/worktrees/`**, branched off an up-to-date default branch. Never build new work in the primary checkout, and never create a worktree next to the repository (`git worktree add ../...`). Fetch first, then `git -C <repo> worktree add .claude/worktrees/<description> -b <type>/<description> origin/<default-branch>`, and switch into it with `EnterWorktree` and that `path` (with a `name` it would call the branch `worktree-<name>`, which breaks the branch rule below). Remove the worktree once the PR is merged.
- **Branch names follow [Conventional Branch](https://conventionalbranch.org/):** `<type>/<description>`, lowercase and hyphen-separated. Types are `feat/`, `fix/`, `hotfix/`, `chore/`, `release/`. Open the description with the tracker reference when there is one (a lowercased ticket key, or `issue-<number>` on GitHub), then two to five words saying what the work does, not what it touches: `fix/issue-123-login-redirect-loop`, `chore/bump-node-24`.
- **PR titles follow Conventional Commits**, like commit subjects: `feat(checkout): remember the delivery address`. Keep the ticket key out of the title; it goes in the body, where it links.
- **Start from green.** Before new work in a fresh worktree, run the tests. Fix failures that were already there first, even unrelated ones, so a regression from the new work can be told apart from an old one.
- **Always open a pull request, and open it early.** Never commit directly to the default branch. Push the branch and open a **draft PR as soon as the first commit exists**, so the work in progress is visible. The PR is the unit of review and merge.
- **Finishing work means pushing it.** Commit, push the branch, and open the PR or update its description, without waiting to be asked. Never push to the default branch.
- **Make meaningful commits throughout development**, in logical, self-contained steps. Each message states what changed and why, so the history reads as the story of the work.
- **Commits and pull requests are always written in English**, whatever language a repository used before.
- **Windows with PowerShell.** Use PowerShell for commands and examples whenever possible. Never split a command across lines with a continuation character (neither `\` nor `` ` ``): keep each command on one line, however long.

## Working across repositories

Sessions start in the folder that holds every clone, the parent of the home repository, and move into the repository the work is in. Several repositories in one session is fine.

- **Read a repository's own instructions before changing it:** its root `CLAUDE.md`, the nearest `CLAUDE.md` of every area you touch, and `docs/agents/` when it exists. Moving into a repository mid-session does not load them by itself.
- **Each repository gets its own worktree, branch and PR**, following its own conventions.
- **A convention from one repository is never applied to another.** If it should hold everywhere, propose it as a change to this file instead.
- **Facts about a repository go into that repository** (its CLAUDE.md, README or docs), in the same PR as the change. Never into memory, and never into the home repository.
- **Memory is personal and holds only how the engineer likes to work.** It stays on the computer it was written on: nothing from memory is copied into a repository. A memory that should become a rule here is proposed as a rewritten rule in a PR, and the engineer decides.
- **A repository without a `CLAUDE.md`:** suggest running `/init` in it first, rather than improvising its details from somewhere else.
- **Agent roles are the same in every repository.** The developer, reviewer, designer, architect and auditor, and the dev loop that runs them, come from the home repository's `dev-loop` plugin. A repository describes itself to them in `docs/agents/dev-loop.md` and keeps no copy of a role; a change to a role is a PR to the plugin.
- **A new repository** gets a `README.md` and a `CLAUDE.md` before the work counts as done, and a line in the local index, built as `REPOSITORIES.md` describes.

## Documentation

Keep documentation current as part of every task; it is never a follow-up step.

- **`README.md`** is for a person new to the project: setup, installation, configuration, usage, commands.
- **`CLAUDE.md`** is for whoever works inside the project, human or assistant: architecture, internal structure, commands, test conventions, code style, key decisions.
- A change to setup, usage or configuration updates the README. A change to architecture, commands or conventions updates the CLAUDE.md.

## Writing

- **User-facing copy** (website content, descriptions, labels, taglines) is written in the engineer's voice: Dutch, based in Japan, Engineering Manager, a bridge between culture and tech. Calm, confident, grounded. Direct and human, short sentences, no filler, no buzzwords or consultant-speak. Not corporate, not overly casual.
- **Copy written during design work goes through the humanizer skill** before it is committed, and then gets the rules above (the engineer's voice, no dashes).
- **Translations follow the local culture, not the source text.** Each language uses the register, forms of address and conventions a native speaker would use in that setting, so it reads as written by someone local; a literal translation reads as machine-made and loses the reader's trust. Put the cultural notes behind the wording next to the translation, so the choices can be reviewed.
- **Text meant to be pasted elsewhere is never hard-wrapped.** A PR description, an email, a ticket or a chat message keeps each paragraph on one line and lets the destination wrap it. Headings, list items and table rows keep their own lines.
- **Tables are always markdown tables**: pipes and a header separator row, never ASCII art or columns aligned with spaces.

## Engineering habits

### No inline comments

If a block of code feels like it needs a comment to explain what it does, extract it into a method with a clear, self-describing name instead. Comments are only summaries on methods, interfaces and classes, and only when the purpose is not already obvious from the name and signature. Keep a summary to one or two sentences; if that is not enough, the design needs another look.

### Structured logging

- Log with named parameters, never string interpolation: `Log.Information("Processing {OrderId}", orderId)`, not `$"Processing {orderId}"`.
- Levels: Trace for internal flow, Debug for diagnostics, Information for business events, Warning for recoverable issues, Error for failures, Critical for system-wide failures. Production defaults to Warning.
- Every log line and metric carries the application version.

### Observability

- Every feature is observable from its first release: traces across every process boundary, structured logs, and metrics for what matters to the business. Use OpenTelemetry.
- Every service exposes a health endpoint that reports the instance and the dependencies it needs.
- Check new telemetry on three points before calling a feature done: it is **available** (its spans and logs actually arrive), **not costly** (no unbounded value such as an id as a metric dimension, no duplicate of an existing signal) and **useful** (it traces back to the request, the user and the session).

### Fail hard

Misconfiguration, a missing prerequisite or a failed validation stops: a non-zero exit or an exception, with a message that says what to do. Never warn and carry on.

### Domain-driven design

- Model the domain with domain-driven design. Its language is the repository's glossary, and the code uses the same words.
- Aggregates guard their own rules and are the only way their state changes. Bounded contexts talk through explicit contracts, never through each other's tables or internals.
- This keeps the road open to an event-driven architecture once a system grows big enough to need one: a context that changes state only through its aggregates and only talks through contracts can start publishing events without a rewrite.
- The domain holds business rules only. No I/O, no framework, and no infrastructure concerns such as persistence, queues, concurrency or background work: those belong in adapters.
- Expected failures are values, not exceptions: return a `Result` or `Result<T>` (succeeded, failed, not found, unauthorized) and let the caller check it. Exceptions are for the unexpected.

### Ports and adapters

- Every external dependency sits behind a port, an interface the domain or application owns; adapters implement it. Every interface has a short summary of what it models and how it is used.
- Every port and every use case has tests. Prefer outside-in tests that run the use case against in-memory adapters, set up with fluent builders.

### Testing

- **End-to-end tests only for critical business flows**: two or three per feature or epic, named before the work starts, and at most 10 to 20 for a whole application, depending on its size. Everything else is a unit or integration test. A page, a language, a screen width, a layout or an animation is never a reason for an end-to-end test. Extend an existing flow before adding a new spec. A suite that grows past this makes every PR slow and flaky; the cost is the time the tests take, and a bigger machine is not the fix.
- **Ask the engineer before writing a new end-to-end test.** Name the flow and why it is critical, and wait for their yes.
- **Check every UI change in a real browser, and only what it touches**: the rest of the app needs no walk. Scroll through and screenshot each section and form the change touches, at desktop and phone width, and try the real interactions: typing, an invalid value, saving. Reading the page text or a screenshot of the top of the page is not a check.
- **Browser tests and screenshot scripts use Playwright's bundled headless browser, never the installed Chrome**: no `channel: "chrome"`. On a new profile, Chrome on Windows signs in with an empty password to see whether the account has one. Windows counts each time as a failed sign-in, and ten within ten minutes lock the engineer out of the computer. When something only shows in the installed Chrome, keep one browser open instead of starting a new one per check.

### Fast pipelines

- **A CI run aims at 10 minutes or less as a whole, and so does a deploy**: from push to result and from merge to running, every job counted together, as the person waiting sees it. It is a soft target. A slower run still passes, and the pipeline reports it as a warning, so the slowdown is visible and gets fixed before more work lands on it.
- **Speed comes from the pipeline itself, never from a longer timeout.** Cache what does not change between runs, keyed on its lock file, so a code change rebuilds only the code. Build each thing once per run, run independent jobs side by side, and keep end-to-end suites to the critical flows (Testing).
- **Every job sets a timeout well above the target**, only to stop a stuck job before it runs for hours on paid runner time. A timeout never enforces the 10 minutes: a run with an empty cache is allowed to take longer.
- **A PR blocked by something outside its changes goes to the engineer within 10 minutes.** When what holds a PR is not in its diff (a check that fails on the default branch too, CI billing, a runner that is down or times out, an outage), spend at most 10 minutes on it: re-run the failed jobs once, and when a change can fix the cause, make it in a separate PR. Then tell the engineer what blocks it, in the system's own words, what was tried and what they need to do. Never change the blocked PR or weaken a check to get around it.

### Security first

- Secrets never go into a repository, a log line or a URL. They come from the environment or a secret store.
- Validate input at every trust boundary.
- Authenticate and authorize by default. An open endpoint is a deliberate, written decision.
- Give every token and identity the least privilege that does the job.
- A change that touches authentication, input handling or secrets gets a security review before it is ready.
