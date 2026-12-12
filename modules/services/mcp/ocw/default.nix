{
  config,
  pkgs,
  inputs,
  ...
}:

let
  port = 18766;
  package = inputs.ocw-mcp.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  systemd.services.ocw-mcp = {
    description = "MIT OpenCourseWare practice-problem MCP server";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    environment.TZ = "America/Toronto";
    serviceConfig = {
      ExecStart = "${package}/bin/ocw-mcp --host 127.0.0.1 --port ${toString port}";
      Restart = "on-failure";
      DynamicUser = true;
      # downloaded pdfs; safe to wipe
      CacheDirectory = "ocw-mcp";
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      PrivateDevices = true;
      NoNewPrivileges = true;
      CapabilityBoundingSet = "";
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
        "AF_UNIX"
      ];
      MemoryMax = "1G";
    };
  };

  # cached pdfs are only a speedup; drop ones nobody has opened in a month
  systemd.tmpfiles.rules = [ "e /var/cache/private/ocw-mcp/pdf - - - 30d" ];

  services.mcpProxy.ocw = {
    hosts = [
      "ocw.mcp.internal.craftcat.dev"
      "ocw.craftcat.dev"
    ];
    inherit port;
    # OCW_MCP_PATH_SECRET
    secretPathVar = "OCW_MCP_PATH_SECRET";
    envFile = config.age.secrets."ocw-mcp-caddy.env".path;
  };
}
