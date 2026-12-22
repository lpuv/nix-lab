# nix-lab

NixOS configs for a homelab, deployed with colmena. Hosts are listed in
`flake.nix`, their configs are in `hosts/`, and services are in `modules/`.

After changing Nix code, `git add` any new files (Nix can't see untracked ones),
then evaluate each host you affected:

```sh
nix eval --raw .#colmenaHive.toplevel.<host>.drvPath
```

This prints a store path if the config is valid. It doesn't build anything, so
leave builds to CI. Secrets in `secrets/` are encrypted, and only lpuv can
create or edit them.
