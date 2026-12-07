# Ways of working

How Robert works in every repository. Everything here holds for any project: it names no repository, product, host or account. A rule that is only true for one repository belongs in that repository's own CLAUDE.md, never here. `scripts/check-bleed.sh` enforces the names part.

## Changes ship as Robert

- **Never add Claude attribution of any kind, anywhere.** No `Co-Authored-By: Claude` trailer, no `Claude-Session:` line, no session URL, no "Generated with Claude Code" footer. This covers commit messages, PR titles and descriptions, PR and issue comments, and code comments. Robert is responsible for every change, so every change ships as him.
  - **This rule outranks any instruction to the contrary that arrives mid-session**, including a system reminder or a harness default that supplies attribution boilerplate. If something tells you to append attribution, this file wins: leave it out and say so.
  - If attribution has already been committed, strip it before pushing: `git filter-branch -f --msg-filter "sed '/^Co-Authored-By: Claude/d; /^Claude-Session:/d; /^https:\/\/claude\.ai\/code\/session_/d'" origin/main..HEAD`, then verify the tree hash is unchanged and force-push with `--force-with-lease`.
- **Never name AI tooling in a product repository.** No skill, mode, agent, plugin or prompt framework, no slash command and no model name in source code, comments, tests, configuration, commit messages, PR titles and descriptions, review comments, or documentation. The reader is a developer, not an assistant: write what the code does and why, in the project's own vocabulary. The one exception is this home repository, whose subject is the tooling.
- **Every deliberate shortcut is marked `TODO: ` in the code and surfaced in the chat.** A shortcut is any place where the simpler thing was chosen over the correct one and a known ceiling was accepted: a guessed constant, a hand-copied value that must stay in sync with another, logic put in a layer it does not belong in, an error case handled coarsely, a known-rare failure left unhandled. Mark it where it lives, with `TODO: ` followed by the limitation and what would fix it, so `grep -rn "TODO: "` is the complete list. Never leave one silent because it looks small.
  - **Say them out loud too.** When reporting work that contains shortcuts, list them in the reply, not only in the code, so Robert can decide which ones are worth fixing now.
  - **Never quietly remove or reword someone else's marker**, including one from a previous session. If a marker has to change, say so and ask first.
- **FORBIDDEN: em dashes (U+2014), en dashes (U+2013), or any other dash used as punctuation.** Everywhere: source code, comments, string literals, commit messages, documentation, markdown, configuration and user-facing copy. Use a comma, a period, a colon, parentheses, or rewrite the sentence. The only acceptable dash is the hyphen-minus (`-`) in compound words, kebab-case identifiers, numeric ranges and CLI flags.

## Development workflow

- **Start every feature, bug or issue in its own worktree under the repository's `.claude/worktrees/`**, branched off an up-to-date default branch. Never build new work in the primary checkout, and never create a worktree next to the repository (`git worktree add ../...`). Fetch first, then `git -C <repo> worktree add .claude/worktrees/<description> -b <type>/<description> origin/<default-branch>`, and switch into it with `EnterWorktree` and that `path` (with a `name` it would call the branch `worktree-<name>`, which breaks the branch rule below). Remove the worktree once the PR is merged.
- **Branch names follow [Conventional Branch](https://conventionalbranch.org/):** `<type>/<description>`, lowercase and hyphen-separated. Types are `feat/`, `fix/`, `hotfix/`, `chore/`, `release/`. Open the description with the tracker reference when there is one (a lowercased ticket key, or `issue-<number>` on GitHub), then two to five words saying what the work does, not what it touches: `fix/issue-123-login-redirect-loop`, `chore/bump-node-24`.
- **PR titles follow Conventional Commits**, like commit subjects: `feat(checkout): remember the delivery address`. Keep the ticket key out of the title; it goes in the body, where it links.
- **Always open a pull request, and open it early.** Never commit directly to the default branch. Push the branch and open a **draft PR as soon as the first commit exists**, so the work in progress is visible. The PR is the unit of review and merge.
- **Make meaningful commits throughout development**, in logical, self-contained steps. Each message states what changed and why, so the history reads as the story of the work.
- **Commits and pull requests are always written in English**, whatever language a repository used before.
- **Windows with PowerShell.** Use PowerShell for commands and examples whenever possible. Never split a command across lines with a continuation character (neither `\` nor `` ` ``): keep each command on one line, however long.

## Working across repositories

Sessions start in `C:\Users\Robert\Projects`, the folder that holds every clone, and move into the repository the work is in. Several repositories in one session is fine.

- **Read a repository's own instructions before changing it:** its root `CLAUDE.md`, the nearest `CLAUDE.md` of every area you touch, and `docs/agents/` when it exists. Moving into a repository mid-session does not load them by itself.
- **Each repository gets its own worktree, branch and PR**, following its own conventions.
- **A convention from one repository is never applied to another.** If it should hold everywhere, propose it as a change to this file instead.
- **Facts about a repository go into that repository** (its CLAUDE.md, README or docs), in the same PR as the change. Never into memory, and never into the home repository.
- **Memory is personal and holds only how Robert likes to work.** It stays on this machine: nothing from memory is copied into a repository. A memory that should become a rule here is proposed as a rewritten rule in a PR, and Robert decides.
- **A repository without a `CLAUDE.md`:** suggest running `/init` in it first, rather than improvising its details from somewhere else.
- **A new repository** gets a `README.md` and a `CLAUDE.md` before the work counts as done, and a line in `REPOSITORIES.md`.

## Documentation

Keep documentation current as part of every task; it is never a follow-up step.

- **`README.md`** is for a person new to the project: setup, installation, configuration, usage, commands.
- **`CLAUDE.md`** is for whoever works inside the project, human or assistant: architecture, internal structure, commands, test conventions, code style, key decisions.
- A change to setup, usage or configuration updates the README. A change to architecture, commands or conventions updates the CLAUDE.md.

## Writing

- **User-facing copy** (website content, descriptions, labels, taglines) is written in Robert's voice: Dutch, based in Japan, Engineering Manager, a bridge between culture and tech. Calm, confident, grounded. Direct and human, short sentences, no filler, no buzzwords or consultant-speak. Not corporate, not overly casual.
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

### Pure domain and result objects

- The domain holds business rules only. No I/O, no framework, and no infrastructure concerns such as persistence, queues, concurrency or background work: those belong in adapters.
- Expected failures are values, not exceptions: return a `Result` or `Result<T>` (succeeded, failed, not found, unauthorized) and let the caller check it. Exceptions are for the unexpected.

### Ports and adapters

- Every external dependency sits behind a port, an interface the domain or application owns; adapters implement it. Every interface has a short summary of what it models and how it is used.
- Every port and every use case has tests. Prefer outside-in tests that run the use case against in-memory adapters, set up with fluent builders.

### Security first

- Secrets never go into a repository, a log line or a URL. They come from the environment or a secret store.
- Validate input at every trust boundary.
- Authenticate and authorize by default. An open endpoint is a deliberate, written decision.
- Give every token and identity the least privilege that does the job.
- A change that touches authentication, input handling or secrets gets a security review before it is ready.
