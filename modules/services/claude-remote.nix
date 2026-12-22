{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:

# always-on claude code, reached through remote control (claude.ai/code or
# the app), that can ssh to the other hosts as their restricted claude user
# (modules/claude-access.nix)
let
  # claude-code is unfree; allow just this package, not all of nixpkgs
  package =
    (import inputs.nixpkgs {
      inherit (pkgs.stdenv.hostPlatform) system;
      config.allowUnfreePredicate = pkg: lib.getName pkg == "claude-code";
    }).claude-code;

  home = "/var/lib/claude";
  workDir = "${home}/work";
  domain = "internal.craftcat.dev";

  # ed25519 host keys of every colmena host, from known_hosts and
  # matching the agenix keys in secrets/secrets.nix where a host has one.
  # a new host needs its key here before claude can reach it
  hostKeys = {
    pinwheel = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEoyMZ7SuyKkvW3uVa58EA7vdAJ3Qnr12kn00izS6D+C";
    media = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII/uOFftIZeJwH8Uzdhp8/dNuB99LgLbkCBUTrvgr1zk";
    panel = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA55f+d/8U6RmUkyAFFTFJCFJZNc3wzFbt372AQvRhTW";
    dns = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILSsbpk5MPFi/r1J9bL6wusL+MgCMjmM5GMel5zmlfwm";
    cfproxy = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIB4yG5KMgJEoQIEvmjO/mPRbdEa3XgqXVPmo4XbyyQhs";
    trilium = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKQQl6yw9m4IU+2V3jZQFN+nPJydZrisE2nx8203qRb/";
    finance = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICoBodQeGhu1oqTr8uar7OF7pXMRRcE5LxeuKXdCe0Cj";
    twitch-miner = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFVWa8ujcarXMwQv7BdNwQAZqj9Ege2SuoW/rSYHwyhx";
    changes = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAdqqN7h/VBft1St/GBTolzeaWGf/Cjulx4XqTr/DlFC";
    timeline = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAQBTvmNm85zsM7wCS1zawuUDavrEQuRLNETlb0Wb715";
    home = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFkkwtRixT8Nqne7ZFPVGJ2o585WRzsTmyR0+Xxw81Xs";
    monitor = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIODW6IaDHSN2Xz+XS6Necb5IaH74CexwxciZ1DjoSfhY";
    mcp = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKzgTHbc41kZ/7BKQOFOo8PcVev2SVaCX+VtBhVn6ux7";
  };

  # everywhere claude can log in: every host but this one
  targets = lib.remove "mcp" (lib.attrNames hostKeys);

  sshConfig = pkgs.writeText "claude-ssh-config" ''
    # `ssh media` works as well as the full name
    CanonicalizeHostname yes
    CanonicalDomains ${domain}

    # only the keys in /etc/ssh/ssh_known_hosts, which nix manages; ignore
    # anything written to ~/.ssh/known_hosts
    StrictHostKeyChecking yes
    UserKnownHostsFile /dev/null

    # the hosts that let this user in: ${lib.concatStringsSep " " targets}
    Host ${lib.concatMapStringsSep " " (h: "${h}.${domain}") targets}
      User claude
      IdentityFile ~/.ssh/id_ed25519
      IdentitiesOnly yes
      # they only accept mcp's ipv4 address (from= in claude-access.nix), and
      # monitor has a bogus :: AAAA record
      AddressFamily inet
  '';

  # instructions for claude, or any other agent that reads AGENTS.md
  agentsMd = pkgs.writeText "claude-agents-md" ''
    # Homelab debugging

    ## Checkmk

    Checkmk monitors the hosts. Its REST API is at
    `https://monitor.craftcat.dev/cmk/check_mk/api/1.0`. Log in as the read-only
    automation user `claude`, with the secret in
    `${config.age.secrets."checkmk-claude".path}`.

    Never print the secret or put it in a command's arguments. Pass the header
    on stdin instead. For example, to list every service that isn't OK:

    ```bash
    printf 'Authorization: Bearer claude %s' "$(cat ${config.age.secrets."checkmk-claude".path})" |
      curl -sS -G -H @- -H 'Accept: application/json' \
        --data-urlencode 'query={"op": "!=", "left": "state", "right": "0"}' \
        --data-urlencode 'columns=host_name' \
        --data-urlencode 'columns=description' \
        --data-urlencode 'columns=state' \
        --data-urlencode 'columns=plugin_output' \
        https://monitor.craftcat.dev/cmk/check_mk/api/1.0/domain-types/service/collections/all
    ```

    Hosts are at `/domain-types/host/collections/all`. This user is only for
    reading, so if something in Checkmk needs changing, say so instead.
  '';
in
{
  # this host is where claude runs from, not somewhere it logs in to
  services.claudeAccess.enable = false;

  environment.systemPackages = [ package ];

  # read-only checkmk automation user, for the rest api on monitor
  age.secrets."checkmk-claude" = {
    file = ../../secrets/checkmk-claude.age;
    owner = "claude";
  };

  users.users.claude = {
    isSystemUser = true;
    group = "claude";
    inherit home;
    createHome = true;
    # for signing in by hand: sudo -u claude -i
    useDefaultShell = true;
    # read this host's own journal without root
    extraGroups = [ "systemd-journal" ];
  };
  users.groups.claude = { };

  programs.ssh.knownHosts = lib.mapAttrs (name: publicKey: {
    hostNames = [
      "${name}.${domain}"
      name
    ];
    inherit publicKey;
  }) hostKeys;

  systemd.tmpfiles.rules = [
    "d ${home}/.ssh 0700 claude claude -"
    "L+ ${home}/.ssh/config - - - - ${sshConfig}"
    "d ${workDir} 0750 claude claude -"
  ];

  systemd.services.claude-remote = {
    description = "Claude Code remote control";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    # the tools claude runs: ssh, git, nix and the rest of the system
    path = [
      package
      "/run/current-system/sw"
    ];
    serviceConfig = {
      # a copy, since claude may not load a symlink that leaves its directory
      ExecStartPre = "${pkgs.coreutils}/bin/install -m 0444 ${agentsMd} ${workDir}/AGENTS.md";
      ExecStart = "${package}/bin/claude remote-control";
      StandardOutput = "null";
      User = "claude";
      Group = "claude";
      WorkingDirectory = workDir;
      # also covers the time before anyone has signed in
      Restart = "always";
      RestartSec = "30s";
      # claude runs arbitrary commands, so the fence is the unprivileged user:
      # keep it there and away from the rest of the filesystem
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ReadWritePaths = [ home ];
      ProtectHome = true;
      PrivateTmp = true;
    };
  };
}
