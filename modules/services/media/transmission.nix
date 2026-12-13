 { lib, config, pkgs, ... }:
 {
  config.virtualisation.oci-containers.containers = {
    transmission = {
      image = "docker.io/haugene/transmission-wireguard:main";
      ports = ["9091:9091"];
      volumes = [
        "/media/torrents:/media/torrents"
        "/media/config/transmission:/config"
        "/media/config/transmission/wg-config:/wg-config"
      ];
      environment = {
        TZ = "America/Toronto";
        TRANSMISSION_WEB_HOME = "/config/flood-for-transmission/";
        LOCAL_NETWORK = "192.168.2.0/24";
        WHITELIST = "*.*.*.*";
        CONFIG_FILE = "/wg-config/ca-trt-wg-001.conf";
        SKIP_DNS_OVERRIDE = "true";
      };
      extraOptions = [
        "--cap-add=NET_ADMIN"
        "--dns=1.1.1.1"
        "--sysctl=net.ipv4.conf.all.src_valid_mark=1"
      ];
      privileged = true;
      labels = { "io.containers.autoupdate" = "registry"; };
      entrypoint = lib.mkForce "/bin/sh";

      cmd = [
        "-c"
        ''
          set -e
          mkdir -p /sys2
          mount -t sysfs sysfs /sys2 --make-private
          exec dumb-init -vv /opt/wireguard/start.sh
        ''
      ];

     };

    # Keeps a Windscribe ephemeral port forward alive (they expire weekly) and
    # sets Transmission's peer port to it over RPC. Unofficial: uses the
    # Windscribe app API with an authHash from a logged-in desktop app.
    windscribe-port = {
      image = "docker.io/dumbaspl/windscribe-ephemeral-port-torrent:latest";
      environment = {
        # transmission publishes 9091 on the host; RPC needs no auth
        TRANSMISSION_URL = "http://127.0.0.1:9091";
        # the tool insists on credentials; transmission ignores them with rpc auth off
        TRANSMISSION_USERNAME = "unused";
        TRANSMISSION_PASSWORD = "unused";
      };
      # WINDSCRIBE_AUTH_HASH
      environmentFiles = [ config.age.secrets."windscribe-port.env".path ];
      extraOptions = [
        "--network=host"
        "--cap-drop=ALL"
        "--security-opt=no-new-privileges"
        "--read-only"
      ];
      dependsOn = [ "transmission" ];
      labels = { "io.containers.autoupdate" = "registry"; };
    };
   };

  config.services.caddy.virtualHosts."dl.media.internal.craftcat.dev" = {
    extraConfig = ''
      import ${config.age.secrets.caddy.path}
      reverse_proxy http://127.0.0.1:9091
    '';
  };

  config.systemd.services."podman-transmission".serviceConfig = {
    # Wait 5 minutes before trying to restart the service after a failure.
    RestartSec = "5min";
  };
 }
