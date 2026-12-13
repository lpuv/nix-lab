{ lib, config, ... }:
{
  services.sonarr = {
    enable = true;
    group = "media";
  };

  systemd.services.sonarr.serviceConfig = {
    # Group-writable files/dirs so the rest of the media group (bazarr, transmission) can write
    UMask = lib.mkForce "0002";

    # Revert #483483
    # LXC handles the isolation; systemd trying to do it again breaks .NET for some reason
    PrivateDevices = lib.mkForce false;
    PrivateUsers = lib.mkForce false;
    ProtectProc = lib.mkForce "default";
    RestrictNamespaces = lib.mkForce false;
  
    # Allow .NET to access the host's entropy/randomness
    SystemCallFilter = lib.mkForce [ ];
  
    # Required for .NET JIT in restricted environments
    MemoryDenyWriteExecute = lib.mkForce false;
  };
  
  services.caddy.virtualHosts."sonarr.media.internal.craftcat.dev" = {
    extraConfig = ''
      import ${config.age.secrets.caddy.path}
      reverse_proxy http://localhost:8989
    '';
  };

  # public calendar feed for gcal, exposed via cloudflare tunnel (cfproxy)
  # api key is substituted in nix store 
  services.caddy.environmentFile = config.age.secrets."sonarr-cal.env".path;
  services.caddy.virtualHosts."http://:8990" = {
    extraConfig = ''
      @cal path /{$SONARR_CAL_TOKEN}/Sonarr.ics
      handle @cal {
        rewrite * /feed/v5/calendar/Sonarr.ics?unmonitored=true&apikey={$SONARR_API_KEY}
        reverse_proxy http://localhost:8989
      }
      respond 404
    '';
  };
  networking.firewall.allowedTCPPorts = [ 8990 ];
}
