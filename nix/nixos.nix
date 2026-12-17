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
  # The package, told of the SDK and the variables where any are given.
  package =
    if cfg.dotnetSdk == null && cfg.environment == { } then
      cfg.package
    else
      cfg.package.override {
        dotnetSdk = cfg.dotnetSdk;
        inherit (cfg) environment;
      };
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

    dotnetSdk = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      example = lib.literalExpression "pkgs.dotnetCorePackages.combinePackages [ pkgs.dotnet-sdk_10 pkgs.dotnet-sdk_11 ]";
      description = ''
        The .NET SDK Passenger takes, given as DOTNET_ROOT unless you set that yourself, before any SDK on your PATH.
        A nixpkgs SDK, several combined, or one built with workloads in it (its dotnet at its top or in share/dotnet).
        Without it or an SDK on your login shell's PATH, Passenger finds none, as NixOS puts none where .NET's installers
        would.
      '';
    };

    environment = lib.mkOption {
      type = lib.types.attrsOf (lib.types.coercedTo lib.types.package toString lib.types.str);
      default = { };
      example = lib.literalExpression ''
        {
          ANDROID_HOME = "''${androidSdk}/share/android-sdk";
          JAVA_HOME = pkgs.jdk17_headless;
        }
      '';
      description = ''
        Variables Passenger and everything it runs (builds, the terminal) take where your login shell sets none: what an
        SDK's workloads need, such as the Android workload's ANDROID_HOME and JAVA_HOME. A program they need on the PATH
        goes in your packages instead, as Passenger takes its PATH from your login shell.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ package ];
  };
}
