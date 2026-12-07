# CLAUDE.md: GitHub runners server

One server that runs TableTab's GitHub Actions runners. It exists so that CI runs at any hour without a laptop that has to stay awake. The server starts clean every night, so leftovers from one day's jobs never reach the next. `README.md` in this folder is the operating manual: daily commands and setting the server up from scratch. Read it before changing anything here, and keep it in step with the files.

## Layout

| Path | What it is |
|---|---|
| `terraform/` | Terraform for the Hetzner Cloud server the GitHub Actions runners live on, and the volume that outlives it |
| `nixos/` | The NixOS system of that server: a flake, `configuration.nix` and the script its runner service runs |

## The server

One Hetzner CX33 (`github-runner`) on NixOS, serving TableTab's CI under the runner label `tabletab`. It is a live machine that jobs run on, deploys included: ask before a `terraform apply`, a reinstall or a reboot.

- Terraform only claims the machine (`terraform/main.tf`); NixOS replaces the stock image afterwards, which is why the server resource ignores changes to `image` and `ssh_keys`. The state is in Azure Storage (account `tabletapinfra`, the one TableTab's Terraform uses, container `personal-automation`), so Terraform needs `az login`. That account keeps earlier versions of a state and has a delete lock (`terraform-state`), both set by hand because no Terraform owns it. `HCLOUD_TOKEN` is a user environment variable, never a file here.
- The runners' GitHub token is `/persist/token.env`, on a Hetzner volume (`hcloud_volume.persist`) that a reinstall or a new server leaves alone. NixOS finds the volume through the udev name `/dev/persist-volume`, formats it when empty and mounts it with `nofail`, so a missing volume still leaves a machine that takes SSH. Both runner units carry `RequiresMountsFor` and fail without it. Put on the volume only what must outlive the system: the checkout, `applied` and `out-of-rotation` stay in the state directory on the system disk, which the night wipes on purpose.
- The two runner units are built with `lib.mkMerge` from `runnerService`. Do not go back to `//`: it replaces a whole nested attribute, and dropped `RequiresMountsFor` from the unit that sets `unitConfig` itself.
- The runners are not defined here. `nixos/tabletab-runners.sh` runs table-tab's `scripts/runner.sh` from a checkout of its `master`, so the runner image and the Playwright browser follow that repository. It has two modes, each a systemd unit in `configuration.nix`: `sync` (boot and hourly) and `maintain` (nightly).
- **Neither mode may stop a runner that is running a job.** A runner is taken out of rotation by removing its custom labels on GitHub (it gets no new job, a running one carries on), the script waits until no job runs, and only then touches containers. What was removed is written to `out-of-rotation` in the state directory first, and every run starts by putting back what an earlier one left. Keep that order in any change, and test it on the server with a fake `Runner.Worker` process (`docker exec -d <runner> bash -c "exec -a Runner.Worker sleep 60"`).
- `runner.sh up` runs with its default `RUNNER_AUTO_LABEL`, so it sets the `RUNNER_LABEL` repository variable when a laptop cleared it. `runner.sh down` only ever runs through `stop_runners`, with `RUNNER_AUTO_LABEL=false`: the server must not clear that variable, or jobs fall to GitHub-hosted runners during a restart.
- The `maintain` unit reboots through `SuccessAction=reboot`, not from the script: a script that asks for the reboot is killed by it and leaves a failed unit after a good night.
- `sync` replaces the runners only when `fingerprint` changed: the three paths in table-tab that `runner.sh up` builds the containers from, the token and the count. Those paths are a copy of what table-tab's script reads.
- The night (04:00 in Japan) is a chain: `nixos-upgrade` builds the newest system from this repository's `master` with `operation = "boot"`, and on success starts the `maintain` unit, which drains, removes every container, image, volume and the checkout, and reboots. So a merged change to `nixos/` deploys without a step, a broken one fails the build and leaves the machine as it was. Evaluate before merging (Commands).
- The server also sends its CPU, load, memory, disk and network metrics to TableTab's SigNoz ingest (`otel.tabletab.app`, no token) through `services.opentelemetry-collector` in `configuration.nix`. It is the contrib build because only that one has the host metrics receiver. The receiving side lives in TableTab's `infra/signoz/casting.yaml.tftpl` and `Caddyfile.tftpl`: a change to that endpoint breaks the export without touching anything else, so the only sign is the metrics stopping in SigNoz.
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
cmd /c "ssh github-runner nix run nixpkgs#shellcheck -- /dev/stdin < github-runners\nixos\tabletab-runners.sh"
```
