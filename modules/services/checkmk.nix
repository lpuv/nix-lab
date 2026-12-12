{ config, pkgs, lib, inputs, ... }:

{
  virtualisation.oci-containers.containers."checkmk" = {
    image = "docker.io/checkmk/check-mk-raw:2.4.0-latest";
    
    ports = [
      "8080:5000"
      "8000:8000"
    ];
    
    volumes = [
      # Using a named volume isolates the data from host user
      "checkmk_sites:/omd/sites"
      "/etc/localtime:/etc/localtime:ro"
      # The image ships no ssh client; lend it the host's for SSH datasource programs (e.g. glinet)
      "/nix/store:/nix/store:ro"
      "${pkgs.openssh}/bin/ssh:/usr/local/bin/ssh:ro"
    ];
    
    extraOptions = [ 
      # Grants Checkmk the ability to ping other containers
      "--cap-add=NET_RAW"    
      "--health-on-failure=kill" # surely i won't regret this...
      # Don't count failed checks while the site is still starting
      "--health-start-period=5m"
    ];
    labels = { "io.containers.autoupdate" = "registry"; };
  };

  # Site tmp (pidfiles, sockets) lives on the persistent volume. Stale pidfiles
  # left by a kill make services fail on the next boot, which feeds the
  # health-kill loop, so start every container with an empty tmp.
  systemd.services.podman-checkmk.preStart = lib.mkAfter ''
    vol=$(${config.virtualisation.podman.package}/bin/podman volume inspect checkmk_sites --format '{{.Mountpoint}}' 2>/dev/null || true)
    if [ -n "$vol" ] && [ -d "$vol/cmk/tmp" ]; then
      find "$vol/cmk/tmp" -mindepth 1 -delete
    fi
  '';

  networking.firewall.allowedTCPPorts = [ 8080 8000 3000 ];
}
