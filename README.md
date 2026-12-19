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
| `scripts/check-bleed.sh` | What is true of one repository stays in that repository: its names, its domain and its decisions never reach another one through the shared rules. |
| Machine setup (`Chocolatey.config`, `.wezterm.lua`, `aliases`, `.gitconfig`) | A new Windows computer is ready for work by installing from these files, not by remembering what the last one had. |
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
- `scripts/check-bleed.sh` fails when `WAYS-OF-WORKING.md`, `REPOSITORIES.md` or the plugin names one of the owner's repositories on GitHub, or a product. It runs on every pull request, where only public repositories are visible. Run it locally with `sh scripts/check-bleed.sh` in Git Bash, signed in with `gh`, to check the private ones too.
## Chocolatey
- Install Chocolatey by running the following command in Powershell: `Set-ExecutionPolicy Bypass -Scope Process -Force; iex ((New-Object System.Net.WebClient).DownloadString('https://chocolatey.org/install.ps1'))`
- Download the `Chocolatey.config` file
- To install all packages run: `choco install CONFIGFILELOCATION -y`
- For listing all installed packages: `choco list`
- For finding a new package: `choco find YOURPACKAGENAME`
- For getting more details about a single package: `choco find YOURPACKAGENAME -e --detail`
## Cmder
The `CmderConfig.xml` file can be imported into the Cmder application and contains the following:
- Preferred console settings
- Git aliases
- Chocolatey aliases
- Some other handy personal aliases
## GitHub runners
A Hetzner Cloud server on NixOS that runs the GitHub Actions runners for TableTab (Terraform for the server, a Nix flake for the system). See [github-runners/README.md](github-runners/README.md) for daily use and how to set it up again.
## Home network
Scripts for the home router (Netgear R7800 on OpenWrt: NordVPN with a kill switch, DNS forced through the Pi-hole) and the Pi-hole. See [home-network/README.md](home-network/README.md) for daily use and how to set it up again.
