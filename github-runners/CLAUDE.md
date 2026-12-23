# CLAUDE.md: GitHub runners server

One server that runs GitHub Actions jobs, today TableTab's and Laudate Plutum's. It exists so that CI runs at any hour without a laptop that has to stay awake, and so that a job never gets root on the server or the long-lived token. The server starts clean every night, so leftovers from one day's jobs never reach the next. `README.md` in this folder is the operating manual: daily commands and setting the server up from scratch. Read it before changing anything here, and keep it in step with the files.

## Layout

| Path | What it is |
|---|---|
| `terraform/` | Terraform for the Hetzner Cloud server the GitHub Actions runners live on, and the volume that outlives it |
| `nixos/` | The NixOS system of that server: a flake, `configuration.nix` with the list of repositories, and the script its units run |

## The server

One Hetzner CX53 (`github-runner`, 16 vCPUs) on NixOS that runs GitHub Actions jobs for the repositories listed in `nixos/configuration.nix`, today TableTab under the runner label `tabletab` and Laudate Plutum under `laudate-plutum`. The server never serves a public repository: a pull request from a stranger would run its code here. It is a live machine that jobs run on, deploys included: ask before a `terraform apply`, a reinstall or a reboot.

- Terraform only claims the machine (`terraform/main.tf`); NixOS replaces the stock image afterwards, which is why the server resource ignores changes to `image` and `ssh_keys`. The state is in Azure Storage (account `tabletapinfra`, the one TableTab's Terraform uses, container `personal-automation`), so Terraform needs `az login`. That account keeps earlier versions of a state and has a delete lock (`terraform-state`), both set by hand because no Terraform owns it. `HCLOUD_TOKEN` is a user environment variable, never a file here.
- The runners' GitHub token is `/persist/token.env`, on a Hetzner volume (`hcloud_volume.persist`) that a reinstall or a new server leaves alone. NixOS finds the volume through the udev name `/dev/persist-volume`, formats it when empty and mounts it with `nofail`, so a missing volume still leaves a machine that takes SSH. The runner units and the nightly maintenance carry `RequiresMountsFor` and fail without it. Put on the volume only what must outlive the system: images and caches live in each runner user's home on the system disk, which the night wipes on purpose.
- A change of `server_type` is applied in place: the provider cuts the server's power, changes the type and starts it again. With `keep_disk = false` the disk grows with the type, and Hetzner never shrinks it, so a smaller type afterwards replaces the server. README, "Changing the server size", has the steps. The size itself is worked out from one gate filling 4 vCPUs and the runners sharing the CPU evenly, not measured (the `TODO:` at `server_type`).
- The root filesystem follows the disk: `boot.growPartition` and `fileSystems."/".autoResize` in `configuration.nix` grow the root partition and then its filesystem at every boot, and change nothing when both already reach the end of the disk. The disko layout sets the size only when the system is installed, so without them the bigger disk of a bigger server type would stay unused.
- Every unit that runs `runner-server.sh` is built with `lib.mkMerge` from `serverService`. Do not go back to `//`: it replaces a whole nested attribute, and once dropped `RequiresMountsFor` from a unit that set `unitConfig` itself.
- **Nothing from a repository runs outside a runner container.** `repositories` in `configuration.nix` lists what is served: repository, count, labels, volumes. Each runner (`<name>-<n>`, as many as the entry's `count`) gets a system user `runner-<name>-<n>` with linger and a rootless Docker daemon (`virtualisation.docker.rootless`, a unit of that user's manager), and a unit `github-runner-<name>-<n>.service`. The server fetches and executes nothing from a repository, and root has no Docker daemon.
- `nixos/runner-server.sh` has four modes, each run by units in `configuration.nix`: `slot` (one runner, one job), `check` (hourly), `maintain` (nightly) and `report` (after a unit failed).
- **The long-lived token never enters a container.** `slot` asks GitHub for a just-in-time runner configuration (`generate-jitconfig`), good for one job of one runner, and hands the container only that, through the docker client's environment and never on its command line. It unsets the token before it becomes the docker client.
- A slot unit is `Restart=on-success` without a start limit: the container ends with its job and the unit starts again. A failure leaves it failed, which fires `OnFailure` once, and `check` starts failed slots again every hour. Do not make it `Restart=always`: a broken token would then send a span every few seconds.
- Slot units are `restartIfChanged = false`, so a `nixos-rebuild switch` never restarts a runner under a job: a changed definition applies when the runner starts for its next job. Two exceptions: removing a unit (a lower `count`) stops it at once, and a switch that changes the rootless Docker unit (a new Docker version, its settings) restarts every runner user's daemon, job or not.
- **No mode may stop a runner that is running a job.** `maintain` takes a runner down by deleting its registration, which GitHub refuses for a busy runner, then looks for a `Runner.Worker` process in its container, and only then stops the unit. Keep that order in any change.
- A runner container runs with `--network host`: only then does a job reach on `127.0.0.1` a port published by a container it started (TableTab's screenshot browser). On the default bridge it does not. The daemon is per runner and not per repository because TableTab's jobs listen on fixed ports, so two runners in one network collide.
- **Do not remove the two settings on the rootless Docker unit** (`systemd.user.services.docker.environment` in `configuration.nix`). With Docker's default (`DETACH_NETNS`), the daemon and every container on host networking stay in the server's own network: two runners share one `127.0.0.1` and a job reaches what listens on the server. With the default port driver each daemon forwards published ports to the server's loopback, and the second daemon fails on the first free port (32768). Both seen with two runners side by side on 2026-11-27, the first in a real job.
- A runner container gets `RUNNER_MANUALLY_TRAP_SIG=1`, which makes the runner end on a stop signal. Without it the container's first process ignores the signal, `systemctl stop` hangs for 90 seconds and the unit ends as failed. A stopped runner exits with 143, which the unit counts as success (`SuccessExitStatus`).
- `slot` pulls the runner image before it registers, so GitHub never lists a runner that is still downloading.
- Failures and the hourly sign of life go to SigNoz as spans (`send_span`): service `github-runner-server`, span `runner_server.run`, attributes `runner_server.unit`, `runner_server.result`, `runner_server.host` and `runner_server.message`. No alert rule reads them yet (the `TODO:` at `otlpEndpoint` in `configuration.nix`). Once table-tab has one, it filters on those names, and renaming one becomes a change in two repositories.
- The server also sends its CPU, load, memory, disk and network metrics to TableTab's SigNoz ingest (`otel.tabletab.app`, no token) through `services.opentelemetry-collector` in `configuration.nix`, to the same `otlpEndpoint` as the spans. It is the contrib build because only that one has the host metrics receiver. The receiving side lives in TableTab's `infra/signoz/casting.yaml.tftpl` and `Caddyfile.tftpl`: a change to that endpoint breaks the export without touching anything else, so the only sign is the metrics stopping in SigNoz.
- The `maintain` unit reboots through `SuccessAction=reboot`, not from the script: a script that asks for the reboot is killed by it and leaves a failed unit after a good night.
- The night (04:00 in Japan) is a chain: `nixos-upgrade` builds the newest system from this repository's `master` with `operation = "boot"`, and on success starts the `maintain` unit, which takes the runners down, removes every container, image and volume of every runner's daemon, and reboots. So a merged change to `nixos/` deploys without a step, a broken one fails the build and leaves the machine as it was. Evaluate before merging (Commands).
- `nixos/admin.pub` is read by both sides: Terraform finds the uploaded Hetzner key by it, NixOS authorises it for root. It carries no email comment; keep it that way.
- Windows has no Nix. Anything that needs it runs in the `nixos/nix` Docker image, or on the server itself.
- `.gitattributes` pins LF for `github-runners/`: the script runs on Linux and the flake is read from a Windows mount.

## Commands

Run these from the repository root.

Evaluate the NixOS configuration (the whole system, without building it) after changing anything in `github-runners/nixos/`:

```powershell
docker run --rm -e "NIX_CONFIG=experimental-features = nix-command flakes" -v "${PWD}\github-runners\nixos:/flake" nixos/nix nix eval --raw /flake#nixosConfigurations.github-runner.config.system.build.toplevel.drvPath
```

Check the Terraform (needs `az login` and `terraform init` once, README step 2):

```powershell
terraform -chdir=github-runners/terraform validate
```

Lint the runner script, on the server because it has Nix:

```powershell
cmd /c "ssh github-runner nix run nixpkgs#shellcheck -- /dev/stdin < github-runners\nixos\runner-server.sh"
```
