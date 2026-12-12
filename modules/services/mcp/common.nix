{
  config,
  lib,
  pkgs,
  ...
}:

# shared front door for the mcp servers on this host: each one gets a caddy
# vhost that only answers on a secret path, since claude.ai custom connectors
# can't send auth headers of their own
let
  cfg = config.services.mcpProxy;

  # caddy expands a missing env var to "", which would put a server on //mcp
  # with no secret at all, so refuse to start unless every secret is set
  checkSecrets = pkgs.writeShellScript "mcp-check-secrets" (
    lib.concatMapStrings (s: ''
      if ! ${pkgs.gnugrep}/bin/grep -Eq '^[[:space:]]*(export[[:space:]]+)?${s.secretPathVar}=.+' ${s.envFile}; then
        echo "${s.secretPathVar} is missing or empty in ${s.envFile}" >&2
        exit 1
      fi
    '') (lib.attrValues cfg)
  );
in
{
  options.services.mcpProxy = lib.mkOption {
    default = { };
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          hosts = lib.mkOption {
            type = lib.types.nonEmptyListOf lib.types.str;
            description = "vhost names; the first is the primary, the rest become aliases";
          };
          port = lib.mkOption {
            type = lib.types.port;
            description = "localhost port the server listens on";
          };
          secretPathVar = lib.mkOption {
            type = lib.types.str;
            description = "env var (from envFile) holding the secret path segment";
          };
          envFile = lib.mkOption {
            type = lib.types.path;
            description = "env file loaded into caddy, defining secretPathVar and anything extraProxyConfig uses";
          };
          extraProxyConfig = lib.mkOption {
            type = lib.types.lines;
            default = "";
          };
        };
      }
    );
  };

  config = lib.mkIf (cfg != { }) {
    assertions = [
      {
        assertion = lib.allUnique (lib.mapAttrsToList (_: s: s.secretPathVar) cfg);
        message = "services.mcpProxy: each server needs its own secretPathVar";
      }
    ];

    networking.firewall.allowedTCPPorts = [
      80
      443
    ];

    # one env file per server; systemd merges the list
    systemd.services.caddy.serviceConfig.EnvironmentFile = lib.mapAttrsToList (_: s: s.envFile) cfg;
    systemd.services.caddy.serviceConfig.ExecStartPre = [ checkSecrets ];

    services.caddy.virtualHosts = lib.mapAttrs' (
      _: s:
      lib.nameValuePair (builtins.head s.hosts) {
        serverAliases = builtins.tail s.hosts;
        # access logs would contain the secret path
        logFormat = "output discard";
        extraConfig = ''
          import ${config.age.secrets.caddy.path}
          handle /{''$${s.secretPathVar}}/mcp {
            rewrite * /mcp
            # the servers only accept a localhost host and no origin
            reverse_proxy 127.0.0.1:${toString s.port} {
              header_up Host 127.0.0.1:${toString s.port}
              header_up -Origin
              ${s.extraProxyConfig}flush_interval -1
            }
          }
          handle {
            respond 404
          }
        '';
      }
    ) cfg;
  };
}
