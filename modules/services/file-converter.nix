{
  config,
  pkgs,
  inputs,
  ...
}:

# static site for the in-browser file converter (~/projects/file-converter);
# nothing runs server side, caddy just hands out files
let
  site = inputs.file-converter.packages.${pkgs.stdenv.hostPlatform.system}.default;
  hashedAsset = ''\.[0-9a-f]{10}\.(wasm|ttf|json|js|mjs)$'';
in
{
  networking.firewall.allowedTCPPorts = [
    80
    443
  ];

  services.caddy.virtualHosts."convert.craftcat.dev" = {
    serverAliases = [ "convert.${config.networking.hostName}.internal.craftcat.dev" ];
    extraConfig = ''
      import ${config.age.secrets.caddy.path}
      root * ${site}

      # spell out the types so the wasm, which is most of the bytes, gets compressed too
      encode {
        zstd
        gzip
        match {
          header Content-Type text/*
          header Content-Type application/javascript*
          header Content-Type application/json*
          header Content-Type application/wasm*
          header Content-Type font/*
          header Content-Type image/svg+xml*
        }
      }

      # every store path has mtime 1, so drop last-modified or browsers
      # treat the unhashed files as fresh for years
      header {
        X-Content-Type-Options nosniff
        Referrer-Policy no-referrer
        -Last-Modified
      }

      @hashed path_regexp ${hashedAsset}
      header @hashed Cache-Control "public, max-age=31536000, immutable"
      @unhashed not path_regexp ${hashedAsset}
      header @unhashed Cache-Control no-cache

      file_server
    '';
  };
}
