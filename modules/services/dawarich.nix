{ config, pkgs, lib, ... }:

{


  networking.firewall = {
    allowedTCPPorts = [
      80
    ];
  };

  services.dawarich = {
    enable = true;
    user = "dawarich";
    group = "dawarich";
    localDomain = "timeline.craftcat.dev";
    environment = {
      TIME_ZONE = "America/Toronto";
      PHOTON_API_HOST = "photon.komoot.io";
      PHOTON_API_USE_HTTPS = "true";
      # https://github.com/NixOS/nixpkgs/blob/23bf3288d87fd6d46b0f2ef6e7050b770839f5d6/nixos/modules/services/web-apps/dawarich.nix#L36
      # why is http the default??
      APPLICATION_OVERRIDE = "https"; # overrides http.
    };
  };

  # for some reason the default nginx force terminates http. this breaks CSRF
  # as the requests come from cloudflare with https as the X-Forwarded-Proto
  # https://github.com/NixOS/nixpkgs/blob/23bf3288d87fd6d46b0f2ef6e7050b770839f5d6/nixos/modules/services/web-apps/dawarich.nix#L758
  services.nginx = {
    appendHttpConfig = ''
        map $http_x_forwarded_proto $dawarich_forwarded_proto {
          default $http_x_forwarded_proto;
          ""      $scheme;
        }
    '';
    virtualHosts."timeline.craftcat.dev".locations."@proxy" = {
      recommendedProxySettings = lib.mkForce false;
      extraConfig = ''
          proxy_set_header Host               $host;
          proxy_set_header X-Real-IP          $remote_addr;
          proxy_set_header X-Forwarded_For    $proxy_add_x_forwarded_for;
          proxy_set_header X-Forwarded-Proto  $dawarich_forwarded_proto;
          proxy_set_header X-Forwarded-Host   $host;
          proxy_set_header X-Forwarded-Server $hostname;
    '';
    };
  };
}
