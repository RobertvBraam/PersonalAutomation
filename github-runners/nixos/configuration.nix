{
  config,
  lib,
  modulesPath,
  pkgs,
  ...
}:

let
  # How many jobs run on this machine at the same time, from all repositories
  # together. A repository with waiting jobs gets a place before one that
  # already has a job running, and alone it gets every place.
  # TODO: the disk holds two by a sum done by hand. In GB, the system takes 13,
  # TableTab's images and caches 10, Laudate Plutum's 18, and two jobs write 10
  # each: 61 of the 75. A higher number, or another repository, has to fit in it.
  maxJobs = 2;

  # The repositories this machine runs jobs for. Each has an unprivileged user
  # with a Docker daemon of its own, and so one set of images and caches that
  # all its jobs share. Two kinds of runners take its jobs, one job at a time in
  # a fresh container on that daemon:
  #   full   one per repository, for `runs-on: <label>`. Its job can use Docker
  #          and any port. There is one, because what such a job starts has fixed
  #          names and ports, so two of them on one daemon would collide.
  #   light  one per repository, for `runs-on: <label>-light`. Its job has no
  #          Docker and a network of its own, so it runs beside the full one.
  #          There is one, because a job may keep its build folder in a cache,
  #          and two jobs in one build folder break each other.
  # `volumes` are named volumes of the daemon: what a job should find again in
  # the next one. The workspace is not one of them: it is removed after every
  # job. `jobGB` is what the biggest job writes to the disk on top of them.
  # TODO: two jobs that start at the same time on an empty cache, the first ones
  # after the night, can both install the same tool into it. The tools guard
  # against that with locks, except setup-node and setup-dotnet.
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
      label = "tabletab";
      jobGB = 3;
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
      label = "laudate-plutum";
      jobGB = 10;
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

  # What a builder that a job starts (docker buildx) keeps of its layers. It
  # drops the ones used longest ago first, so what the last builds used stays:
  # one Laudate Plutum image is 6 GB of layers.
  buildkitConfig = pkgs.writeText "buildkitd.toml" ''
    [worker.oci]
      gc = true
      maxUsedSpace = "10GB"
  '';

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

  # Every runner: its repository's entry plus a name, a kind and the label its
  # jobs ask for.
  runners = lib.concatLists (
    lib.mapAttrsToList (name: cfg: [
      (
        cfg
        // {
          inherit name;
          user = "runner-${name}";
          kind = "full";
        }
      )
      (
        cfg
        // {
          name = "${name}-light";
          user = "runner-${name}";
          kind = "light";
          label = "${cfg.label}-light";
        }
      )
    ]) repositories
  );
  users = map (name: "runner-${name}") (lib.attrNames repositories);
  unitOf = runner: "github-runner-${runner.name}";

  # The runners as runner-server.sh reads them (read_runners).
  runnerList = pkgs.writeText "runners" (
    lib.concatMapStrings (runner: ''
      ${unitOf runner}.service ${runner.repository} ${runner.label} ${runner.user} ${
        config.users.users.${runner.user}.home
      } ${toString runner.jobGB}
    '') runners
  );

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
      RUNNER_LIST = "${runnerList}";
      MAX_JOBS = toString maxJobs;
    };
    serviceConfig = {
      RuntimeDirectory = "runner-server";
      RuntimeDirectoryMode = "0700";
      RuntimeDirectoryPreserve = true;
    };
  };

  # One runner. The dispatcher starts it when a job waits, and it ends with that
  # job. A changed definition is not applied under a running job: it takes
  # effect when the runner starts again. A runner that is stopped ends with code
  # 143, which is not a failure. Removing a big workspace can take a while.
  runnerService =
    runner:
    lib.nameValuePair (unitOf runner) (
      lib.mkMerge [
        serverService
        {
          description = "GitHub Actions runner (${runner.kind}) for ${runner.repository}, one job per container";
          onFailure = reportFailure;
          restartIfChanged = false;
          startLimitIntervalSec = 0;
          unitConfig.RequiresMountsFor = persist;
          environment = {
            REPOSITORY = runner.repository;
            RUNNER_USER = runner.user;
            RUNNER_NAME = unitOf runner;
            RUNNER_KIND = runner.kind;
            RUNNER_LABEL = runner.label;
            RUNNER_VOLUMES = lib.concatStringsSep " " (
              runner.volumes ++ [ "${buildkitConfig}:/root/.docker/buildx/buildkitd.default.toml:ro" ]
            );
            RUNNER_IMAGE = runnerImage;
          };
          serviceConfig = {
            EnvironmentFile = tokenFile;
            ExecStart = run "slot";
            ExecStopPost = run "tidy";
            TimeoutStopSec = "10min";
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

  # A repository's jobs run as its own user and reach nothing of root's and
  # nothing of another repository's: not the token, not its containers, not its
  # ports. The user's manager starts at boot (linger) and runs that user's
  # Docker daemon.
  # TODO: images and volumes stay between the jobs of one runner, so a job can
  # leave a changed image or cache for the next one, until the night removes
  # them. Removing them after every job would close that, at the price of a
  # pull and a cold cache per job.
  users.groups = lib.genAttrs users (_: { });
  users.users =
    lib.genAttrs users (user: {
      isSystemUser = true;
      group = user;
      home = "/var/lib/${user}";
      createHome = true;
      autoSubUidGidRange = true;
      linger = true;
    })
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

      # Everything waits for this one, so a call that fails does not take it down
      # for an hour: it tries again every minute, and only the tenth failure in
      # half an hour is reported and left to the hourly check. RestartMode
      # "direct" keeps the ones before that from counting as a failed unit.
      runner-server-dispatch = lib.mkMerge [
        serverService
        {
          description = "Starts a runner for a waiting job, at most ${toString maxJobs} at a time";
          wantedBy = [ "multi-user.target" ];
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          onFailure = reportFailure;
          startLimitIntervalSec = 1800;
          startLimitBurst = 10;
          unitConfig.RequiresMountsFor = persist;
          environment.LOOK_EVERY_SECONDS = "20";
          serviceConfig = {
            EnvironmentFile = tokenFile;
            ExecStart = run "dispatch";
            Restart = "on-failure";
            RestartMode = "direct";
            RestartSec = 60;
            WatchdogSec = "15min";
            NotifyAccess = "all";
          };
        }
      ];

      runner-server-check = lib.mkMerge [
        serverService
        {
          description = "Hourly check of the runners: let the failed ones try again, report a sign of life";
          startAt = "hourly";
          onFailure = reportFailure;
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
          environment.DRAIN_PATIENCE_MINUTES = toString drainPatienceMinutes;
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
