# PersonalAutomation
## Home repository
This is the home repository: the ways of working for every repository Robert works on, and an index of the repositories he owns.
- `WAYS-OF-WORKING.md` holds the rules and habits that hold in every repository. Nothing in it names a repository: what is true of one repository lives in that repository.
- `REPOSITORIES.md` has one line per repository: what it is for, where it is cloned, where to clone it from.
- Sessions start in `C:\Users\Robert\Projects`, the folder that holds every clone, and read both files through that folder's `CLAUDE.md`. That file is in no repository. On a new computer, create it with these two lines:
  ```
  @PersonalAutomation/WAYS-OF-WORKING.md
  @PersonalAutomation/REPOSITORIES.md
  ```
- Sessions read the files from the checkout at `C:\Users\Robert\Projects\PersonalAutomation`, so keep that checkout on `master` and pulled. The first session started inside another repository asks once to allow these imports.
- `scripts/check-bleed.sh` fails when `WAYS-OF-WORKING.md` names a repository from the index. It runs on every pull request; run it locally with `sh scripts/check-bleed.sh` in Git Bash.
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
