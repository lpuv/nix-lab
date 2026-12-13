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
    ../modules/services/media/bazarr.nix
    ../modules/services/media/caddy.nix
    ../modules/services/media/flaresolverr.nix
    ../modules/services/media/jellyfin.nix
    ../modules/services/media/prowlarr.nix
    ../modules/services/media/radarr.nix
    ../modules/services/media/sonarr.nix
    ../modules/services/media/transmission.nix
    # ../modules/services/media/whisper.nix # this uses way too much memory and i never use it
    ../modules/services/media/lingarr.nix
  ];

  networking.hostName = "media.internal.craftcat.dev";
  networking.firewall.allowedTCPPorts = [
    80
    443
  ];

  boot.kernel.sysctl."net.ipv4.conf.all.src_valid_mark" = 1;


  # Cleaned up and fixed hardware graphics configuration
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      intel-media-driver
      intel-vaapi-driver
      libva-vdpau-driver
      libvdpau-va-gl
    ];
  };

  # Make sure the environment variables are exposed globally so systemd services find them
  environment.variables = {
    LIBVA_DRIVERS_PATH = "/run/opengl-driver/lib/dri";
  };


  environment.systemPackages = [
    pkgs.jellyfin
    pkgs.jellyfin-web
    pkgs.jellyfin-ffmpeg
  ];


  users.users = {
    bazarr = {
      isSystemUser = true;
      group = "media";
    };
    jellyfin = {
      isSystemUser = true;
      group = "media";
      extraGroups = [
        "render"
        "video"
      ];
    };
    prowlarr = {
      isSystemUser = true;
      group = "media";
    };
    radarr = {
      isSystemUser = true;
      group = "media";
    };
    sonarr = {
      isSystemUser = true;
      group = "media";
    };
    transmission = {
      isSystemUser = true;
      group = "media";
    };
    lingarr = {
      isSystemUser = true;
      group = "media";
    };
  };
  users.groups.media = {
    gid = 992;
  };

  virtualisation.docker.enable = true;
  systemd.timers.podman-auto-update.wantedBy = [ "multi-user.target" ];

  age.secrets = {
    "caddy" = {
      file = ../secrets/caddy.age;
      owner = "caddy";
      mode = "600";
    };
    "transmission.env".file = ../secrets/transmission.env.age;
    # WINDSCRIBE_AUTH_HASH
    "windscribe-port.env".file = ../secrets/windscribe-port.env.age;
    "sonarr-cal.env" = {
      file = ../secrets/sonarr-cal.env.age;
      owner = "caddy";
      mode = "600";
    };
  };
}
