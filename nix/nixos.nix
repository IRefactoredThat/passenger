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
  shared = import ./options.nix flake { inherit cfg lib pkgs; };
in
{
  options.programs.passenger = shared.options;

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ shared.package ];
  };
}
