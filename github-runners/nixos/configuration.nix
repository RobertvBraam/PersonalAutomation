{
  config,
  lib,
  modulesPath,
  pkgs,
  ...
}:

let
  # The repositories this machine runs jobs for, each with `count` runners. A
  # runner is an unprivileged user with a Docker daemon of its own, and takes
  # one job at a time in a fresh container on that daemon. `labels` are what a
  # workflow's `runs-on` asks for. `volumes` are named volumes of the runner's
  # daemon: what a job should find again in the next one on that runner. The
  # job's workspace is not one of them: it is removed after every job.
  # `maxKeptGB` is what one runner may keep on the disk between two jobs, images
  # and caches together: over it the runner starts over with nothing.
  repositories = {
    table-tab = {
      repository = "RobertvBraam/table-tab";
      # The CX33 has 4 vCPUs and 8 GB, and one PR gate alone starts a backend, a
      # dev server and four browsers.
      # TODO: two gates at once are more than this machine carries. On
      # 2026-11-27 both then failed their slowest tests on timeouts, with this
      # design and with the one before it. One runner for the gate under a label
      # of its own, a machine with more cores, or fewer browsers per gate would
      # fix it.
      count = 2;
      maxKeptGB = 13;
      labels = [ "tabletab" ];
      volumes = [
        "toolcache:/opt/hostedtoolcache"
        "cache:/root/.cache"
        "nuget:/root/.nuget"
      ];
    };
    # Private while its runners are here: the server never serves a public
    # repository (../README.md), so this entry goes before it is made public.
    # Its jobs install Rust themselves, so the toolchain and the crates are
    # volumes too.
    # TODO: one CI run is four jobs, two of them Rust builds, and with TableTab
    # busy beside it the 4 vCPUs cannot keep a run under its 10 minutes. A
    # bigger server type (server_type in ../terraform/main.tf) would.
    laudate-plutum = {
      repository = "RobertvBraam/laudate-plutum";
      # One runner: the disk does not hold two (minFreeGB below has the sum).
      # TODO: so the jobs of its CI runs wait for each other, and a busy day's
      # work takes longer. A server with a bigger disk and more cores would
      # carry the second one again.
      count = 1;
      maxKeptGB = 18;
      labels = [ "laudate-plutum" ];
      volumes = [
        "toolcache:/opt/hostedtoolcache"
        "cache:/root/.cache"
        "rustup:/root/.rustup"
        "cargo:/root/.cargo"
      ];
    };
  };

  # TODO: raised by hand. GitHub stops sending jobs to a runner version some
  # weeks after a newer one is out, which shows as runners that are online and
  # never get a job. Something that raises the pin by itself would remove the
  # chore (table-tab's Dependabot does it for the laptops' compose file).
  runnerImage = "myoung34/github-runner:2.338.2-ubuntu-resolute";

  # What has to be free on the disk before a runner takes a job: what the
  # biggest job, a Rust build, writes on top of what its runner keeps.
  # TODO: the sum that makes the runners fit is done by hand, from what the
  # server used on 2026-12-22 and 2026-12-23. The disk holds 75 GB: the system
  # takes 13, two TableTab runners keep 13 each and write 3 more in a job, and
  # one Laudate Plutum runner keeps 18 and writes 10 more. That is 73. Another
  # runner or a higher maxKeptGB has to fit in it.
  minFreeGB = 10;

  # Where failures, the hourly sign of life and the host metrics go: TableTab's
  # SigNoz.
  # TODO: no alert rule reads the failure spans yet, so a failed runner shows
  # only in SigNoz's traces and nobody is told. Two rules in table-tab's
  # infra/signoz-config/signoz-rules.tf, one on a failed span and one on two
  # hours without any, would post them to Slack.
  otlpEndpoint = "https://otel.tabletab.app";

  # How long the nightly maintenance waits for running jobs before it gives up
  # for that night. Longer than a PR gate, shorter than the weekly mutation run.
  drainPatienceMinutes = 120;

  nixosRelease = "26.05";

  # Where the volume from ../terraform/main.tf is mounted: the one disk a
  # reinstall or a new server leaves alone.
  persist = "/persist";

  # One line, RUNNER_ACCESS_TOKEN=<token>, written to the volume once
  # (../README.md) and never to this repository, which is public. Only root
  # reads it: a runner container gets a registration for one job instead.
  # TODO: one token for every repository, so they all belong to one owner. A
  # repository of another owner needs a token file of its own.
  tokenFile = "${persist}/token.env";

  # Every runner: its repository's entry plus a name of its own, table-tab-1.
  runners = lib.concatLists (
    lib.mapAttrsToList (
      name: cfg: map (number: cfg // { name = "${name}-${toString number}"; }) (lib.range 1 cfg.count)
    ) repositories
  );
  userOf = runner: "runner-${runner.name}";
  unitOf = runner: "github-runner-${runner.name}";
  runnerUnits = map (runner: "${unitOf runner}.service") runners;

  run = mode: "${pkgs.bash}/bin/bash ${./runner-server.sh} ${mode}";
  reportFailure = [ "runner-server-report@%N.service" ];

  # What every unit that runs runner-server.sh shares.
  serverService = {
    path = [
      config.virtualisation.docker.rootless.package
      pkgs.bash
      pkgs.curl
      pkgs.gh
      pkgs.jq
      pkgs.util-linux
    ];
    environment = {
      HOME = "/run/runner-server";
      OTLP_ENDPOINT = otlpEndpoint;
    };
    serviceConfig = {
      RuntimeDirectory = "runner-server";
      RuntimeDirectoryMode = "0700";
      RuntimeDirectoryPreserve = true;
    };
  };

  # One runner. It ends with its job and starts again for the next one. A
  # changed definition is not applied under a running job: it takes effect when
  # the runner starts again. A runner that is stopped ends with code 143, which
  # is not a failure.
  runnerService =
    runner:
    lib.nameValuePair (unitOf runner) (
      lib.mkMerge [
        serverService
        {
          description = "GitHub Actions runner for ${runner.repository}, one job per container";
          wantedBy = [ "multi-user.target" ];
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          onFailure = reportFailure;
          restartIfChanged = false;
          startLimitIntervalSec = 0;
          unitConfig.RequiresMountsFor = persist;
          environment = {
            REPOSITORY = runner.repository;
            RUNNER_USER = userOf runner;
            RUNNER_HOME = config.users.users.${userOf runner}.home;
            RUNNER_NAME = unitOf runner;
            RUNNER_LABELS = lib.concatStringsSep "," runner.labels;
            RUNNER_VOLUMES = lib.concatStringsSep " " runner.volumes;
            RUNNER_IMAGE = runnerImage;
            MAX_KEPT_GB = toString runner.maxKeptGB;
            MIN_FREE_GB = toString minFreeGB;
          };
          serviceConfig = {
            EnvironmentFile = tokenFile;
            ExecStart = run "slot";
            Restart = "on-success";
            RestartSec = 2;
            SuccessExitStatus = 143;
          };
        }
      ]
    );
in
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  system.stateVersion = nixosRelease;
  networking.hostName = "github-runner";
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # Hetzner's x86 types boot through BIOS (the 1M partition). The ESP is there
  # so the same layout also boots a type that uses UEFI.
  boot.loader.grub = {
    efiSupport = true;
    efiInstallAsRemovable = true;
  };

  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/sda";
    content = {
      type = "gpt";
      partitions = {
        boot = {
          size = "1M";
          type = "EF02";
        };
        ESP = {
          size = "512M";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };

  # The volume gets a name that does not carry its Hetzner id, so a replaced
  # volume needs no change here. An empty one is formatted on its first mount.
  # Without the volume the machine still boots and takes SSH, and the runner
  # services refuse to start.
  # TODO: the rule matches any Hetzner volume, which is right while the server
  # has one. A second volume needs the match narrowed to this one's id
  # (ID_SCSI_SERIAL).
  services.udev.extraRules = ''
    SUBSYSTEM=="block", ENV{DEVTYPE}=="disk", ENV{ID_VENDOR}=="HC", ENV{ID_MODEL}=="Volume", SYMLINK+="persist-volume"
  '';
  fileSystems.${persist} = {
    device = "/dev/persist-volume";
    fsType = "ext4";
    autoFormat = true;
    options = [
      "nofail"
      "x-systemd.device-timeout=30s"
    ];
  };

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };

  # A runner's jobs run as its own user and reach nothing of root's and nothing
  # of another runner's: not the token, not its containers, not its ports. The
  # user's manager starts at boot (linger) and runs that user's Docker daemon.
  # A daemon per runner and not per repository, because a runner's container
  # shares its daemon's network: two runners on one daemon would fight over the
  # fixed ports TableTab's jobs listen on.
  # TODO: images and volumes stay between the jobs of one runner, so a job can
  # leave a changed image or cache for the next one, until the night removes
  # them. Removing them after every job would close that, at the price of a
  # pull and a cold cache per job.
  users.groups = lib.listToAttrs (map (runner: lib.nameValuePair (userOf runner) { }) runners);
  users.users =
    lib.listToAttrs (
      map (
        runner:
        lib.nameValuePair (userOf runner) {
          isSystemUser = true;
          group = userOf runner;
          home = "/var/lib/${userOf runner}";
          createHome = true;
          autoSubUidGidRange = true;
          linger = true;
        }
      ) runners
    )
    // {
      root.openssh.authorizedKeys.keyFiles = [ ./admin.pub ];
    };

  virtualisation.docker.rootless.enable = true;

  # Left to its defaults, a daemon without root stays in the server's own
  # network and so does every runner container on it: two runners then share
  # one 127.0.0.1, and a job reaches what listens on the server. With the
  # detached mode off each daemon gets a network of its own. With no port
  # driver it forwards nothing to the server: a port a job publishes exists in
  # its runner's network only, so two runners can publish the same one.
  systemd.user.services.docker.environment = {
    DOCKERD_ROOTLESS_ROOTLESSKIT_DETACH_NETNS = "false";
    DOCKERD_ROOTLESS_ROOTLESSKIT_PORT_DRIVER = "none";
  };

  # What NixOS loads for a root Docker daemon. This machine has none, and a
  # daemon without root cannot be counted on to get them loaded itself.
  boot.kernelModules = [
    "bridge"
    "veth"
    "br_netfilter"
    "xt_nat"
  ];

  zramSwap.enable = true;

  # The night, 04:00 in Japan. First the newest system is built from this
  # repository's master on the newest commit of the NixOS release branch and
  # made the one to boot ("boot", so nothing changes under a running job). When
  # that worked, the maintenance lets the running jobs finish, removes every
  # container, image and volume, and reboots into the new system. A build that
  # fails leaves the machine as it was, with no reboot.
  system.autoUpgrade = {
    enable = true;
    operation = "boot";
    dates = "*-*-* 04:00:00 Asia/Tokyo";
    flake = "github:RobertvBraam/PersonalAutomation?dir=github-runners/nixos#github-runner";
    flags = [
      "--override-input"
      "nixpkgs"
      "github:NixOS/nixpkgs/nixos-${nixosRelease}"
    ];
  };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  # The server's CPU, load, memory, disk and network, sent to the SigNoz that
  # TableTab runs. Only the contrib build has the host metrics receiver. Only the
  # root disk, the volume and the physical interface are counted: the containers'
  # virtual interfaces and mounts come and go with every job. SigNoz's Hosts list
  # reports "Missing default metrics" without the load scraper's
  # system.cpu.load_average.15m.
  # TODO: TableTab's ingest endpoint takes posts without a token, so anyone could
  # send metrics under this server's name. When that endpoint gets a token, add
  # it to the exporter's headers, read from the volume like the runners' token.
  services.opentelemetry-collector = {
    enable = true;
    package = pkgs.opentelemetry-collector-contrib;
    settings = {
      receivers.hostmetrics = {
        collection_interval = "60s";
        scrapers = {
          cpu.metrics."system.cpu.utilization".enabled = true;
          load = { };
          memory.metrics."system.memory.utilization".enabled = true;
          filesystem = {
            include_mount_points = {
              match_type = "strict";
              mount_points = [
                "/"
                persist
              ];
            };
            metrics."system.filesystem.utilization".enabled = true;
          };
          disk.include = {
            match_type = "regexp";
            devices = [ "^(sd[a-z]|vd[a-z]|nvme[0-9]+n[0-9]+)$" ];
          };
          network.exclude = {
            match_type = "regexp";
            interfaces = [
              "^lo$"
              "^veth"
              "^docker"
              "^br-"
            ];
          };
        };
      };
      processors.resourcedetection = {
        detectors = [ "system" ];
        system.hostname_sources = [ "os" ];
      };
      exporters.otlphttp.endpoint = otlpEndpoint;
      service.pipelines.metrics = {
        receivers = [ "hostmetrics" ];
        processors = [ "resourcedetection" ];
        exporters = [ "otlphttp" ];
      };
    };
  };

  systemd.services = lib.mkMerge [
    (lib.listToAttrs (map runnerService runners))
    {
      nixos-upgrade = {
        onSuccess = [ "runner-server-maintenance.service" ];
        onFailure = reportFailure;
      };

      runner-server-check = lib.mkMerge [
        serverService
        {
          description = "Hourly check of the runners: start the failed ones, report a sign of life";
          startAt = "hourly";
          onFailure = reportFailure;
          environment.RUNNER_UNITS = lib.concatStringsSep " " runnerUnits;
          serviceConfig = {
            Type = "oneshot";
            ExecStart = run "check";
          };
        }
      ];

      runner-server-maintenance = lib.mkMerge [
        serverService
        {
          description = "Nightly clean start of the runners: drain, wipe, reboot";
          onFailure = reportFailure;
          unitConfig = {
            RequiresMountsFor = persist;
            SuccessAction = "reboot";
          };
          environment = {
            RUNNER_UNITS = lib.concatStringsSep " " runnerUnits;
            RUNNER_USERS = lib.concatStringsSep " " (map userOf runners);
            DRAIN_PATIENCE_MINUTES = toString drainPatienceMinutes;
          };
          serviceConfig = {
            Type = "oneshot";
            EnvironmentFile = tokenFile;
            ExecStart = run "maintain";
          };
        }
      ];

      "runner-server-report@" = lib.mkMerge [
        serverService
        {
          description = "Reports the failed unit %i to SigNoz";
          serviceConfig = {
            Type = "oneshot";
            ExecStart = run "report %i";
          };
        }
      ];
    }
  ];
}
