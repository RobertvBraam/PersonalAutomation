# PersonalAutomation
## Home repository
This is the home repository: the ways of working that hold in every repository, how to index those repositories, and the setup the work runs on.
### Business case
It is for the engineer who owns these repositories, and for anyone, human or assistant, who works in one of them, on whichever computer. Without it, what one repository learns stays in that repository, every new project starts from nothing, and a single shared instruction file lets the facts of one repository leak into all the others. Each part has its own goal:

| Part | Goal |
|---|---|
| `WAYS-OF-WORKING.md` | The practices that proved themselves in one repository hold in all of them, and a new project has them from its first commit. Every change ships under the name of the engineer who is responsible for it. |
| `REPOSITORIES.md` | Every computer builds its own index of the repositories cloned on it, so a session knows what each one is for without opening them all, and no list of them is published. |
| `plugins/dev-loop/` | The agents that build software (developer, reviewer, designer, architect, auditor) play the same roles, by the same practices, in every repository, and a new project has them from its first Issue. |
| Machine setup (`Chocolatey.config`, `wsl/`, `chrome/`, `.wezterm.lua`, `aliases`, `.gitconfig`) | A new Windows computer is ready for work by installing from these files, not by remembering what the last one had. |
| `home-network/` | Every device in the house is private and free of ads and trackers, without setting anything up on the device. |
| `github-runners/` | CI runs at any hour without a laptop that has to stay awake, on a server that starts clean every night. |
### Using it
- `WAYS-OF-WORKING.md` holds the rules and habits that hold in every repository. Nothing in it names a repository: what is true of one repository lives in that repository.
- `REPOSITORIES.md` says how to build the index: `INDEX.md` in the folder that holds every clone, one line per repository, built on each computer and never committed.
- Every repository is cloned into one folder, next to this one. Sessions start in that folder and read the ways of working, the index instructions and the index through its `CLAUDE.md`, which is in no repository. On a new computer, create it with these three lines, then ask a session there to build the index:
  ```
  @PersonalAutomation/WAYS-OF-WORKING.md
  @PersonalAutomation/REPOSITORIES.md
  @INDEX.md
  ```
- Sessions read the files from this checkout, so keep it on `master` and pulled. The first session started inside another repository asks once to allow these imports.
- `plugins/dev-loop/` is a Claude Code plugin with the agent roles and the dev loop, published from this repository as the `personal-automation` marketplace. Its [README](plugins/dev-loop/README.md) says how a repository turns it on and what the repository writes in its profile, `docs/agents/dev-loop.md`.
## Chocolatey
- Install Chocolatey by running the following command in Powershell: `Set-ExecutionPolicy Bypass -Scope Process -Force; iex ((New-Object System.Net.WebClient).DownloadString('https://chocolatey.org/install.ps1'))`
- Download this repository (on GitHub: Code, Download ZIP) and open an administrator PowerShell in its folder
- To set up a new computer, run: `choco install Chocolatey.config -y; powershell -ExecutionPolicy Bypass -File wsl\set-limits.ps1; powershell -ExecutionPolicy Bypass -File chrome\install-blank-password-guard.ps1`. It installs all packages, limits WSL and keeps browser tests from locking the Windows account (see below)
- To install only the packages: `choco install Chocolatey.config -y`
- For listing all installed packages: `choco list`
- For finding a new package: `choco find YOURPACKAGENAME`
- For getting more details about a single package: `choco find YOURPACKAGENAME -e --detail`
## WSL and Docker limits
Docker Desktop runs inside WSL, the Linux machine within Windows. Without limits WSL takes up to half the memory and every processor, so a heavy build in a container makes the whole computer lag.
- `wsl\set-limits.ps1` limits WSL to a quarter of the memory (at least 4 GB) and half of the processors of the computer it runs on: 8 GB and 8 processors on one with 32 GB and 16 logical processors. Builds take longer, Windows stays responsive.
- The new computer command above runs it. To run it alone: `powershell -ExecutionPolicy Bypass -File wsl\set-limits.ps1`
- It adds `memory` and `processors` to `%USERPROFILE%\.wslconfig`. Limits that are already there and all other settings stay as they are, so it is safe to run again. For other limits, change the numbers in that file.
- The limits apply after WSL restarts: `wsl --shutdown`, then start Docker Desktop again. This stops every container and WSL distribution, so finish running builds first.
## Browser tests and the Windows lockout
On a profile folder it has never used, Chrome tests whether the Windows password is blank by signing in with an empty one. Windows counts that as a failed sign-in, and ten of them within ten minutes lock the account for ten minutes. A browser test or a screenshot script starts Chrome on a new profile every time, so a busy hour of them locks you out of your own computer.
- `chrome\blank-password-guard.cjs` writes Chrome's own answer into a new profile before the browser starts, so Chrome does not ask. It is loaded into every Node process and acts on any browser Node starts with a profile folder, which is how Playwright, Puppeteer and chrome-launcher start theirs.
- The new computer command above installs it. To run it alone: `powershell -ExecutionPolicy Bypass -File chrome\install-blank-password-guard.ps1`
- It copies the guard to `%USERPROFILE%\.chrome-blank-password-guard.cjs` and adds a `--require` for it to the `NODE_OPTIONS` of your account. What is already in `NODE_OPTIONS` stays, so it is safe to run again. Run it again after the guard changes.
- Programs read `NODE_OPTIONS` when they start: restart open terminals, editors and Claude Code.
- Every Node program loads that file from then on. If it is deleted they all stop with `Cannot find module`: run the script again, or take the `--require` out of `NODE_OPTIONS` (Windows Settings, "Edit environment variables for your account").
- A browser started another way (from Python, Bun or a WebDriver server) still makes the check.
- Seen in December 2026: Chrome 159 makes the check headless and in a window. Playwright's bundled headless browser (`chrome-headless-shell`) and its bundled Chromium 148 do not, with or without the guard.
- To see how many failed sign-ins the account has now: `([ADSI]("WinNT://./$env:USERNAME,user")).BadPasswordAttempts.Value`
## Cmder
The `CmderConfig.xml` file can be imported into the Cmder application and contains the following:
- Preferred console settings
- Git aliases
- Chocolatey aliases
- Some other handy personal aliases
## Claude Code
`claude/settings.json` holds the Claude Code plugins. For each one it says where to get it (`extraKnownMarketplaces`, not needed for Anthropic's own catalogue) and whether it is on everywhere (`enabledPlugins`).

| Plugin | Comes from | On |
|---|---|---|
| ponytail | `DietrichGebert/ponytail` | everywhere |
| mattpocock-skills | Anthropic's own catalogue | everywhere |
| humanizer | `blader/humanizer` | everywhere |
| nano-banana | `jakubcurik/nano-banana` | everywhere |
| impeccable | `pbakaus/impeccable` | per repository |

- On a new computer, copy it into place before the first start: `New-Item -ItemType Directory -Force $env:USERPROFILE\.claude; Copy-Item claude\settings.json $env:USERPROFILE\.claude\settings.json`
- On a computer that already has settings, merge the `extraKnownMarketplaces` and `enabledPlugins` keys by hand instead. A copy replaces the whole file.
- Impeccable is registered here but enabled per repository, in that repository's own `.claude/settings.json`. A clone of such a repository offers to install it when the folder is trusted.
- The file does not follow the live settings by itself. After adding a plugin with `/plugin`, add it here too.
### Costs
- **Impeccable's design check** after each edit is a local program with fixed rules: no AI, no API cost. It takes about 0.3 seconds per file (1.9 seconds for a 61-file website).
- **Impeccable's screenshots** stay on the computer and cost no money, but every one the agent reads costs tokens. Impeccable has no setting that caps how many it takes.
- **Generated pictures** come from nano-banana, which shows the price before every call and can keep a daily limit.
## GitHub runners
A Hetzner Cloud server on NixOS that runs the GitHub Actions runners for TableTab and Laudate Plutum (Terraform for the server, a Nix flake for the system). See [github-runners/README.md](github-runners/README.md) for daily use and how to set it up again.
## Home network
Scripts for the home router (Netgear R7800 on OpenWrt: NordVPN with a kill switch, DNS forced through the Pi-hole) and the Pi-hole. See [home-network/README.md](home-network/README.md) for daily use and how to set it up again.
