{ config, pkgs, ... }:

{

  networking.firewall = {
    allowedTCPPorts = [
      8123
    ];
  };

    virtualisation.oci-containers.containers.homeassistant = {
      volumes = [
        "/var/lib/homeassistant:/config"
        "/etc/localtime:/etc/localtime:ro"
        "/run/dbus:/run/dbus:ro"
      ];
      environment.TZ = "America/Toronto";
      image = "ghcr.io/home-assistant/home-assistant:2026.12.3";
      extraOptions = [ 
        "--network=host" 
      ];
      user = "root";
    };



}
