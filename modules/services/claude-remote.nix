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

  sshConfig = pkgs.writeText "claude-ssh-config" ''
    # `ssh media` works as well as the full name
    CanonicalizeHostname yes
    CanonicalDomains internal.craftcat.dev

    Host *.internal.craftcat.dev
      User claude
      IdentityFile ~/.ssh/id_ed25519
      IdentitiesOnly yes
      # not every host key is in the repo, so trust each on first use
      StrictHostKeyChecking accept-new
  '';
in
{
  # this host is where claude runs from, not somewhere it logs in to
  services.claudeAccess.enable = false;

  environment.systemPackages = [ package ];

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
