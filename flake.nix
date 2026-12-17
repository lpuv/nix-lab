{
  description = "A NixOS flake for managing my homelab";

  # ============================================================================
  # Flake Inputs
  # ============================================================================
  # Inputs are the external dependencies of your flake.
  # These are pinned in flake.lock to ensure reproducibility.
  inputs = {
    # The primary package set
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # A utility library to make flakes easier to write
    flake-utils.url = "github:numtide/flake-utils";

    # Unmerged Checkmk PR branch
    checkmk-pr.url = "github:weriomat/nixpkgs/checkmk-agent";

    # The deployment tool
    colmena = {
      url = "github:zhaofengli/colmena";
      # We need to follow the nixpkgs input of colmena to ensure
      # everything uses the same version of nixpkgs.
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # agenix for secret management
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # mit opencourseware practice-problem mcp server
    ocw-mcp = {
      url = "github:lpuv/opencourseware";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # browser-side file converter site
    file-converter = {
      url = "github:lpuv/file-converter";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # ============================================================================
  # Flake Outputs
  # ============================================================================
  # Outputs are the "products" of your flake. These can be packages,
  # NixOS configurations, or, in our case, a Colmena hive.
  # ============================================================================
  outputs =
    {
      self,
      nixpkgs,
      agenix,
      colmena,
      ...
    }@inputs:
    let
      # Define the system architecture you are deploying to.
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};

      # Build a standalone NixOS configuration with the same modules and
      # arguments Colmena applies to every node through `defaults`.
      mkNixosConfiguration =
        hostModule:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = { inherit inputs; };
          modules = [
            agenix.nixosModules.default
            ./hosts/common/default.nix
            ./hosts/common/nix.nix
            ./hosts/common/openssh.nix
            hostModule
            { networking.domain = "internal.craftcat.dev"; }
          ];
        };
    in
    {
      # The primary output for Colmena v0.5+
      # It must be named `colmenaHive`.
      colmenaHive = colmena.lib.makeHive self.outputs.colmena;
      colmena = {
        meta = {
          # This allows Colmena to pass flake inputs to your configurations.
          # It's essential for accessing things like agenix.
          # flake-inputs = inputs;
          specialArgs = { inherit inputs; };
          nixpkgs = pkgs;
        };

        # Default settings for all nodes in the hive.
        # You can override these per-node.
        defaults = {
          deployment.targetUser = "luna";
          deployment.buildOnTarget = true;

          # Special arguments that will be passed to all configurations.
          # This is useful for passing down `pkgs` or other global values.
          # specialArgs =
          # {
          #   inherit inputs system pkgs;
          # };

          imports = [
            agenix.nixosModules.default
            ./hosts/common/default.nix
            ./hosts/common/nix.nix
            ./hosts/common/openssh.nix
          ];

          networking.domain = "internal.craftcat.dev";
        };

        # ====================================================================
        # Define each LXC as a "node" in the hive
        # ====================================================================
        # The key for each node must match the actual hostname of the container.
        media =
          { name, nodes, ... }:
          {
            imports = [ ./hosts/media-lxc.nix ];
            deployment.targetHost = "media.internal.craftcat.dev";
          };

        # "languagetool.internal.craftcat.dev" = {
        #   imports = [ ./hosts/languagetool-lxc.nix ];
        #   deployment.targetHost = "languagetool.internal.craftcat.dev";
        # };

        # "open-webui.internal.craftcat.dev" = {
        #   imports = [ ./hosts/open-webui-lxc.nix ];
        #   deployment.targetHost = "open-webui.internal.craftcat.dev";
        # };

        panel =
          { name, nodes, ... }:
          {
            imports = [ ./hosts/panel-lxc.nix ];
            deployment.targetHost = "panel.internal.craftcat.dev";
          };

        dns =
          { name, nodes, ... }:
          {
            imports = [ ./hosts/dns-lxc.nix ];
            deployment.targetHost = "dns.internal.craftcat.dev";
          };

        cfproxy =
          { name, nodes, ... }:
          {
            imports = [ ./hosts/cfproxy-lxc.nix ];
            deployment.targetHost = "cfproxy.internal.craftcat.dev";
          };

        trilium =
          { name, nodes, ... }:
          {
            imports = [ ./hosts/trilium-lxc.nix ];
            deployment.targetHost = "trilium.internal.craftcat.dev";
          };
        finance =
          { name, nodes, ... }:
          {
            imports = [ ./hosts/finance-lxc.nix ];
            deployment.targetHost = "finance.internal.craftcat.dev";
          };
        
        twitch-miner =
          { name, nodes, ... }:
          {
            imports = [ ./hosts/twitch-miner-lxc.nix ];
            deployment.targetHost = "twitch-miner.internal.craftcat.dev";
          };

        changes =
          { name, nodes, ...}:
          {
            imports = [ ./hosts/changes-lxc.nix ];
            deployment.targetHost = "changes.internal.craftcat.dev";
          };
        
        timeline =
          { name, nodes, ...}:
          {
            imports = [ ./hosts/timeline-lxc.nix ];
            deployment.targetHost = "timeline.internal.craftcat.dev";
          };
        home =
          { name, nodes, ...}:
          {
            imports = [ ./hosts/home-lxc.nix ];
            deployment.targetHost = "home.internal.craftcat.dev";
          };
        monitor =
          {name, nodes, ...}:
          {
            imports = [ ./hosts/monitor-lxc.nix ];
            deployment.targetHost = "monitor.internal.craftcat.dev";
          };
        mcp =
          {name, nodes, ...}:
          {
            imports = [ ./hosts/mcp-lxc.nix ];
            deployment.targetHost = "mcp.internal.craftcat.dev";
          };
      };

      # It's also good practice to expose the raw NixOS configurations.
      # This allows you to build them manually with `nixos-rebuild` if you ever need to.
      nixosConfigurations = {
        "media-lxc" = mkNixosConfiguration ./hosts/media-lxc.nix;
        # "languagetool-lxc" = mkNixosConfiguration ./hosts/languagetool-lxc.nix;
        # "open-webui-lxc" = mkNixosConfiguration ./hosts/open-webui-lxc.nix;
        "panel-lxc" = mkNixosConfiguration ./hosts/panel-lxc.nix;
        "dns-lxc" = mkNixosConfiguration ./hosts/dns-lxc.nix;
        "cfproxy-lxc" = mkNixosConfiguration ./hosts/cfproxy-lxc.nix;
        "trilium-lxc" = mkNixosConfiguration ./hosts/trilium-lxc.nix;
        "twitch-miner-lxc" = mkNixosConfiguration ./hosts/twitch-miner-lxc.nix;
        "finance-lxc" = mkNixosConfiguration ./hosts/finance-lxc.nix;
        "changes-lxc" = mkNixosConfiguration ./hosts/changes-lxc.nix;
        "timeline-lxc" = mkNixosConfiguration ./hosts/timeline-lxc.nix;
        "home-lxc" = mkNixosConfiguration ./hosts/home-lxc.nix;
        "monitor-lxc" = mkNixosConfiguration ./hosts/monitor-lxc.nix;
        "mcp-lxc" = mkNixosConfiguration ./hosts/mcp-lxc.nix;
      };

      devShells.${system}.default = pkgs.mkShell {
        packages = [
          colmena.packages.${system}.colmena
          pkgs.git
        ];
      };
    };
}
