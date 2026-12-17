{ config, lib, ... }:
  let
    routes = {
      "hackwatch.internal.craftcat.dev" = "http://192.168.2.2:8895";
    };
  in {
    services.caddy.virtualHosts = lib.mapAttrs (_: upstream: {
      extraConfig = ''
        import ${config.age.secrets.caddy.path}
        reverse_proxy ${upstream}
      '';
    }) routes;
  }
