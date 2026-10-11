{
  description = "cab's system config";
  nixConfig = {
    extra-substituters = [
      "ssh-ng://eris.keter?trusted=true&base64-ssh-public-host-key=c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUErV1FxcmlOaiszQUxOQWl2eFN0T2JyTUliWk8zMWpuN2ZGQmtWajBzajMgcm9vdEBlcmlz"
      "ssh-ng://baba.keter?trusted=true&base64-ssh-public-host-key=c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUpzNHRNL3AxOVkrcHZYcUw3MStlRlNsc0dTcUN4a0ZSdnp1Y2ZkRjNOS08gcm9vdEBiYWJh"
      # "ssh-ng://baba.keter?trusted=true"
      # "ssh-ng://eris.keter?trusted=true"
      "https://cache.nixos.org"
      "https://helix.cachix.org"
      "https://nix-community.cachix.org"
      "https://nixos-raspberrypi.cachix.org"
    ];
    nix-path = "./.";
    trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "helix.cachix.org-1:ejp9KQpR1FBI2onstMQ34yogDm4OgU2ru6lIwPvuCVs="
      "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
    ];
    # ca-derivations crash nix for whatever reason on most systems I have.
    # IG something-something db needs migration?
    experimental-features = [ "nix-command" "flakes" "pipe-operators" ];
  };

  inputs = {

    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    nixos-raspberrypi.url = "github:nvmd/nixos-raspberrypi/main";

    home-manager.url = "github:nix-community/home-manager/master";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    snm.url = "gitlab:simple-nixos-mailserver/nixos-mailserver";
    snm.inputs.nixpkgs.follows = "nixpkgs";

    nixos-hw.url = "github:nixos/nixos-hardware";

    # nix-doom-emacs.url = "github:thiagokokada/nix-doom-emacs";
    # nix-doom-emacs.inputs.nixpkgs.follows = "nixpkgs";

    plymouth-is-underrated.url = "github:cab404/plymouth-is-underrated";
    # plymouth-is-underrated.url = "/home/cab/data/cab/plymouth-is-underrated";
    plymouth-is-underrated.flake = false;

    # swaycwd.url = "sourcehut:~cab/swaycwd";

  };

  outputs =
    inputs @ { self
    , nixpkgs
    , home-manager
    , ...
    }:
    let
      system = "x86_64-linux";
      patchedPkgs =
        let
          patches = [
            # ./patches/soft-reboot.patch
            # Place your nixpkgs patches here
            # ./patches/v4.patch # Scary one with x86-64-v4 and a _full_ system rebuild
            # ./patches/361716.patch
          ];
          patched = import "${nixpkgs.legacyPackages.${system}.applyPatches {
              inherit patches;
              name = "nixpkgs-patched";
              src = nixpkgs;
          }}/flake.nix";
          invoked = patched.outputs { self = invoked; };
        in
        if builtins.length patches > 0 then invoked else nixpkgs;

      inherit (patchedPkgs) lib;

      prelude = import ./modules/prelude.nix { lib = nixpkgs.lib; };

      specialArgs = {
        inherit inputs prelude; inherit (inputs) nixos-raspberrypi; P = ./.;
      };

      buildSystem = mode: system: modules: {
          # Mode list. You can add your custom pkgs and stuff here
          default = lib.nixosSystem;
          rpi = inputs.nixos-raspberrypi.lib.nixosSystem;
        }.${mode} { inherit modules system specialArgs; };

      hostAttrs = dir: {
        settings = import "${dir}/host-metadata.nix";
        config = import "${dir}/configuration.nix";
        hw-config = import "${dir}/hardware-configuration.nix";
      };

      node = dir: with hostAttrs dir; buildSystem (settings.mode or "default") settings.system [
        config
        hw-config
      ];

      virt-node = dir: with hostAttrs dir; buildSystem "default" settings.system [
        config
        "${nixpkgs}/nixos/modules/virtualisation/build-vm.nix"
      ];

      onPkgs = f: builtins.mapAttrs f patchedPkgs.legacyPackages;

      # Maps over ./nodes directory, reading all of the configs there.
      hosts = with builtins; attrNames (readDir ./nodes);
      nodes = with builtins; listToAttrs (map (a: {name = a; value = ./nodes/${a}; }) hosts);

    in
    {
      source = ./.;

      nixosConfigurations =
        (builtins.mapAttrs (_: node) nodes) //
        {

          # Yup, installer
          installer = buildSystem "default" "x86_64-linux" [
            (nixpkgs + (toString /nixos/modules/installer/cd-dvd/installation-cd-base.nix))
            ./modules/home-manager
            ./modules/sway/system.nix
            ./modules/core.nix
            ({ config, lib, pkgs, ... }: {
              _.user = "nixos";

              networking.networkmanager.enable = true;

              boot.kernelPackages = lib.mkForce pkgs.linuxPackages_latest;

              environment.systemPackages = [
                # config.boot.kernelPackages.chipsec
              ];
              boot.extraModulePackages = with config.boot.kernelPackages; [
                # chipsec
              ];
              home-manager.users.${config._.user}.imports = [
                ./modules/sway/core.nix
              ];
            })
          ];

        }; #// (builtins.mapAttrs (k: v: buildSystem v) (import ./nodes/keter));

      devShells = onPkgs (system: pkgs: with pkgs; {
        default = mkShell {
          buildInputs = [

            nixVersions.latest
            nixpkgs-fmt
            nil
            nix-output-monitor
            nushell

          ];
        };
      });

      packages = {
        x86_64-linux.vm = (virt-node ./nodes/portables/eris).config.system.build.vm;
        x86_64-linux.installer = self.nixosConfigurations.installer.config.system.build.isoImage;
      } // onPkgs (system: pkgs: with pkgs; {
        nix = nixVersions.latest;
      });

      nodeMeta = builtins.mapAttrs (_: h: (hostAttrs h)) nodes;
    };

}
