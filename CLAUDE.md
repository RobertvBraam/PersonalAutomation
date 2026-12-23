# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

The home repository: the ways of working that hold in every repository, how to index those repositories, and the setup the work runs on (machine configuration, the home network, the server that runs the GitHub Actions runners). Its business case and the goal of each part are at the top of `README.md`: check every change against them. Apart from `github-runners/`, nothing here is built or installed by a tool: each file is copied or run by hand where it belongs. **The repository is public.**

@WAYS-OF-WORKING.md
@REPOSITORIES.md

## What belongs here

- `WAYS-OF-WORKING.md` holds only what is true for every repository. Anything true of one repository goes into that repository, and no generic file (`WAYS-OF-WORKING.md`, `REPOSITORIES.md`, `plugins/`) names one.
- `REPOSITORIES.md` says how each computer builds its index of repositories: `INDEX.md` in the folder that holds every clone, one line per repository, never more. The index is never committed, and the detail lives in each repository's own CLAUDE.md.
- `plugins/dev-loop/` holds the roles, which are the same in every repository. Like `WAYS-OF-WORKING.md` it names no repository: a command, path or person a role needs comes from the repository's profile (`docs/agents/dev-loop.md`), never from the plugin. Bump the plugin's `version` with every change, so installed copies update.
- Nothing personal from memory or private notes is committed here.

## Layout

| Path | What it is |
|---|---|
| `WAYS-OF-WORKING.md` | The generic rules and habits, loaded in every session through `../CLAUDE.md`, the `CLAUDE.md` of the folder that holds every clone |
| `REPOSITORIES.md` | How to build the local index of repositories, `../INDEX.md` |
| `.claude-plugin/marketplace.json`, `plugins/dev-loop/` | This repository as a plugin marketplace, and its one plugin: the agent roles and the dev loop every repository uses. Its `README.md` says how a repository adopts it and what its profile holds |
| `Chocolatey.config` | Windows package list, installed with `choco install Chocolatey.config -y` |
| `wsl/` | `set-limits.ps1` limits WSL and Docker to a share of the computer's memory and processors, in `%USERPROFILE%\.wslconfig`. It only adds what is missing |
| `chrome/` | `blank-password-guard.cjs` keeps a browser that Node starts on a new profile from adding a failed Windows sign-in, by writing Chrome's answer to its blank password check into the profile first. `install-blank-password-guard.ps1` copies it into the user's profile and adds it to the account's `NODE_OPTIONS` |
| `CmderConfig.xml` | Cmder (ConEmu) settings export, the old terminal setup |
| `.wezterm.lua`, `aliases` | The move from Cmder: a WezTerm config, and the aliases as Cmder, Git and PowerShell versions |
| `.gitconfig` | Personal Git config. The email is the placeholder `%SECRET%`; keep it that way |
| `claude/settings.json` | Claude Code plugin setup (extra marketplaces, plugins enabled everywhere). Copied to `$env:USERPROFILE\.claude\settings.json` on a new computer. Only these entries: the live settings hold more that does not belong in a public repo |
| `sql/` | One-off SQL Server queries |
| `home-network/` | OpenWrt scripts for the Netgear R7800 router, and the `direct-sites` command for the Pi-hole. Its `CLAUDE.md` holds the detail |
| `github-runners/` | Terraform and the NixOS system of the Hetzner Cloud server the GitHub Actions runners live on. Its `CLAUDE.md` holds the detail |

`home-network/` and `github-runners/` each have a `CLAUDE.md` (how the area works and its commands) and a `README.md` (the operating manual). Read both before changing an area, and keep them in step with the files.

## Commands

The commands for the network scripts and the runner server are in their own `CLAUDE.md`.

Test `wsl/set-limits.ps1` (runs it against throwaway profiles, never the real `.wslconfig`): `powershell -ExecutionPolicy Bypass -File wsl\set-limits-test.ps1`

Test `chrome/blank-password-guard.cjs` (starts no browser): `node chrome\blank-password-guard-test.cjs`

## Conventions

- Every deliberate shortcut is a `TODO: ` comment where it lives: `git grep -n "TODO: "` lists them.
- Script errors go through `fail`, which prints a message saying what to do and exits non-zero.
- Commit subjects are plain imperative sentences; PR titles follow Conventional Commits (`feat(home-network): ...`).
