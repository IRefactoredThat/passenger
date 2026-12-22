{
  description = "Passenger, an IDE for C# and .NET";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Only for the names of its themes (nix/themes.nix).
    passenger-themes = {
      url = "github:Zaneris/passenger-themes";
      flake = false;
    };
  };

  outputs =
    { self, nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      each = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = each (pkgs: rec {
        passenger-ide = pkgs.callPackage ./nix/package.nix { };
        default = passenger-ide;
      });

      apps = each (pkgs: {
        default = {
          type = "app";
          program = nixpkgs.lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.passenger-ide;
        };
      });

      # The names programs.passenger.theme takes besides those declared, for an enum of one's own.
      lib.themes = nixpkgs.lib.attrNames (import ./nix/themes.nix self);

      overlays.default = final: _prev: {
        passenger-ide = final.callPackage ./nix/package.nix { };
      };

      homeManagerModules.default = import ./nix/home-manager.nix self;
      homeModules.default = self.homeManagerModules.default;
      nixosModules.default = import ./nix/nixos.nix self;

      formatter = each (pkgs: pkgs.nixfmt);
    };
}
