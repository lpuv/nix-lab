{ config, pkgs, lib, ... }:

let
  version = "5.13.1";
  context = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [ ./Containerfile ./entrypoint.sh ];
  };
  tag = builtins.substring 0 8 (
    builtins.hashString "sha256" (builtins.readFile ./Containerfile + builtins.readFile ./entrypoint.sh)
  );
  image = "localhost/brightspace-mcp:${version}-${tag}";
in
{
  systemd.tmpfiles.rules = [
    "d /srv/brightspace-mcp 0700 2000 2000 -"
  ];

  systemd.services.brightspace-mcp-image = {
    description = "Build the Brightspace MCP image";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    path = [ config.virtualisation.podman.package ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "30min";
    };
    script = ''
      podman image exists ${image} || podman build --network=host --pull=newer --build-arg VERSION=${version} -t ${image} ${context}
      podman images --format '{{.Repository}}:{{.Tag}}' | grep '^localhost/brightspace-mcp:' | grep -vx '${image}' | xargs -r podman rmi || true
    '';
  };

  virtualisation.oci-containers.containers.brightspace-mcp = {
    inherit image;
    pull = "never";
    volumes = [ "/srv/brightspace-mcp:/home/node" ];
    environment = {
      D2L_BASE_URL = "https://mycourses2.mcgill.ca";
      D2L_HTTP_PORT = "18765";
      D2L_REMEMBER_MFA = "true";
      D2L_NO_UPDATE_CHECK = "1";
      TZ = "America/Toronto";
    };
    # D2L_USERNAME, D2L_PASSWORD, D2L_HTTP_TOKEN, KEYRING_PASSWORD
    environmentFiles = [ config.age.secrets."brightspace-mcp.env".path ];
    # the server only binds 127.0.0.1, so caddy reaches it over host networking
    extraOptions = [
      "--network=host"
      "--user=2000:2000"
      "--shm-size=1g"
      "--cap-drop=ALL"
      "--security-opt=no-new-privileges"
      "--read-only"
      "--tmpfs=/tmp"
    ];
  };

  systemd.services.podman-brightspace-mcp = {
    requires = [ "brightspace-mcp-image.service" ];
    after = [ "brightspace-mcp-image.service" ];
  };

  services.mcpProxy.brightspace = {
    hosts = [
      "brightspace.mcp.internal.craftcat.dev"
      "brightspace.craftcat.dev"
      # the tunnel still points here until it's moved to the name above
      "brightspace.internal.craftcat.dev"
    ];
    port = 18765;
    # D2L_HTTP_TOKEN, MCP_PATH_SECRET
    secretPathVar = "MCP_PATH_SECRET";
    envFile = config.age.secrets."brightspace-mcp-caddy.env".path;
    extraProxyConfig = ''
      header_up Authorization "Bearer {$D2L_HTTP_TOKEN}"
    '';
  };
}
