{ config, pkgs, inputs, ... }:

{
  imports = [
    # Import the common configuration for all hosts.
    ../modules/common.nix
    ../modules/services/checkmk-agent.nix
    ../modules/services/cloudflared.nix
    ../modules/services/caddy.nix
    ../modules/services/external-routes.nix
  ];

  # Set the hostname for this container.
  networking.hostName = "cfproxy.internal.craftcat.dev";
  networking.firewall.allowedTCPPorts = [ 80 443 ];

  # Define the agenix secrets for Cloudflared.
  age.secrets = {
    # This secret contains the Cloudflare Tunnel token.
    "cloudflared-token" = {
      file = ../secrets/cloudflared.age;
      owner = "cloudflared";
      mode = "600";
    };
    "caddy" = {
      file = ../secrets/caddy.age;
      owner = "caddy";
      mode = "600";
    };
  };
}

