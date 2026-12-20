{
  config,
  lib,
  ...
}:

# lets the always-on claude code on mcp (modules/services/claude-remote.nix)
# ssh in to look around: one key, only from mcp, and nothing that changes
# the system
let
  cfg = config.services.claudeAccess;

  # generated on mcp as the claude user, so the private half never leaves it:
  key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILjWO89o+h32/jnwyQluWyI1z/7PljZZRSEC0qY89V+O claude@mcp";

  # mcp.internal.craftcat.dev; an address because sshd runs with UseDns off,
  # so from= never matches a hostname
  mcpAddress = "192.168.2.16";
in
{
  options.services.claudeAccess.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "let the claude user on mcp ssh in for read-only debugging";
  };

  config = lib.mkIf cfg.enable {
    warnings = lib.optional (lib.hasInfix "REPLACE_ME" key) "services.claudeAccess: the claude key in modules/claude-access.nix is still a placeholder, so nothing can log in as claude yet";

    users.users.claude = {
      isNormalUser = true;
      # reads every unit's journal without root
      extraGroups = [ "systemd-journal" ];
      # restrict: no pty, so no root pager to shell out of, and no forwarding
      openssh.authorizedKeys.keys = [ ''restrict,from="${mcpAddress}" ${key}'' ];
    };

    # systemctl status/show/cat and journalctl already work without root for
    # this user. sudo only covers what needs root, with the arguments pinned:
    # a wildcard would let journalctl vacuum, systemctl mount an image, or
    # nixos-rebuild run arbitrary code through --option
    security.sudo.extraRules = [
      {
        users = [ "claude" ];
        commands =
          map
            (command: {
              inherit command;
              options = [ "NOPASSWD" ];
            })
            [
              # listening sockets with their processes
              "/run/current-system/sw/bin/ss -tulpn"
              # root containers, where a host has them
              "/run/current-system/sw/bin/podman ps -a"
              "/run/current-system/sw/bin/docker ps -a"
            ];
      }
    ];
  };
}
