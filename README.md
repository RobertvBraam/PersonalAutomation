# PersonalAutomation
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
## Claude Code
`claude/settings.json` holds the Claude Code plugin setup: the extra plugin marketplaces (ponytail, impeccable) and the plugins enabled everywhere (ponytail, mattpocock-skills).
- On a new computer, copy it into place before the first start: `New-Item -ItemType Directory -Force C:\Users\Robert\.claude; Copy-Item claude\settings.json C:\Users\Robert\.claude\settings.json`
- On a computer that already has settings, merge the `extraKnownMarketplaces` and `enabledPlugins` keys by hand instead. A copy replaces the whole file.
- Impeccable is registered here but enabled per repository, in that repository's own `.claude/settings.json` (my-mechenical-me-website, and table-tab next). A clone of such a repository offers to install it when the folder is trusted.
- The file does not follow the live settings by itself. After adding a plugin with `/plugin`, add it here too.
## GitHub runners
A Hetzner Cloud server on NixOS that runs the GitHub Actions runners for TableTab (Terraform for the server, a Nix flake for the system). See [github-runners/README.md](github-runners/README.md) for daily use and how to set it up again.
## Home network
Scripts for the home router (Netgear R7800 on OpenWrt: NordVPN with a kill switch, DNS forced through the Pi-hole) and the Pi-hole. See [home-network/README.md](home-network/README.md) for daily use and how to set it up again.
