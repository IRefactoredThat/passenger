# Passenger for every user of a NixOS machine: the package, its menu entry, icons and file types. Each person's settings
# are their own (Home Manager's programs.passenger, nix/home-manager.nix).
flake:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.passenger;
in
{
  options.programs.passenger = {
    enable = lib.mkEnableOption "Passenger, an IDE for C# and .NET";

    package = lib.mkOption {
      type = lib.types.package;
      default = flake.packages.${pkgs.stdenv.hostPlatform.system}.passenger-ide;
      defaultText = lib.literalExpression "passenger.packages.\${system}.passenger-ide";
      description = "The Passenger package to install.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
  };
}
