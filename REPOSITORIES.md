# Repositories

The index of repositories is built on each computer and never committed. Which repositories are cloned differs per computer, and a public list says more than anyone needs to see. The index lives as `INDEX.md` in the folder that holds every clone (the parent of the home repository), and that folder's `CLAUDE.md` loads it next to the ways of working.

## When to build it

- `INDEX.md` is missing, or a clone in the folder is not in it.
- A repository was cloned, removed or archived, or its purpose changed.
- Someone asks for a fresh one.

## How to build it

1. Find the repositories: every folder directly inside the folder that holds the clones and has a `.git`. Skip everything else.
2. For each one, read the opening of its `README.md` and `CLAUDE.md`, its business case when it has one, and get its remote with `git -C <folder> remote get-url origin`. Read no further: the index needs one sentence, not the details.
3. Write one line per repository, in alphabetical order: `- **<folder>**: <what it is for, in one sentence>. <owner>/<name>`. Say what it is for, not how it is built. Add "(no README)" or "(no CLAUDE.md)" when one is missing, so a session knows to suggest `/init` there.
4. Write the whole file in one go, replacing the old one. It starts with `# Index` and the date it was built.

The index only says what each repository is for. Before working in one, read its own `CLAUDE.md`: everything else lives there.
