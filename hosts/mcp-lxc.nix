{
  config,
  pkgs,
  inputs,
  ...
}:

{
  imports = [
    ../modules/common.nix
    ../modules/services/checkmk-agent.nix
    ../modules/services/caddy.nix
    ../modules/services/mcp/common.nix
    ../modules/services/mcp/brightspace
    ../modules/services/mcp/ocw
    ../modules/services/file-converter.nix
    ../modules/services/claude-remote.nix
  ];

  networking.hostName = "mcp";

  systemd.timers.podman-auto-update.wantedBy = [ "multi-user.target" ];

  age.secrets = {
    "caddy" = {
      file = ../secrets/caddy.age;
      owner = "caddy";
      mode = "600";
    };
    "brightspace-mcp-caddy.env" = {
      file = ../secrets/brightspace-mcp-caddy.env.age;
      owner = "caddy";
      mode = "600";
    };
    "brightspace-mcp.env".file = ../secrets/brightspace-mcp.env.age;
    "ocw-mcp-caddy.env" = {
      file = ../secrets/ocw-mcp-caddy.env.age;
      owner = "caddy";
      mode = "600";
    };
  };
}
