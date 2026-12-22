# What the Home Manager and NixOS modules share: the options naming the package and what it is given, and the package
# with those that are set (nix/package.nix's arguments of the same names, jdk being its javaSdk).
flake:
{
  cfg,
  lib,
  pkgs,
}:

let
  # A package, or the absolute path of a folder.
  installation = lib.types.nullOr (lib.types.either lib.types.package (lib.types.strMatching "/.*"));
  # nixpkgs refuses its Android SDK for one missing setting at a time, so both are said at once, where its licence isn't
  # accepted; any other failure is left to say itself. Never accepted here: it is the person's agreement with Google.
  androidSdk =
    if
      (builtins.tryEval (if cfg.androidSdk == null then "" else "${cfg.androidSdk}")).success
      || pkgs.config.android_sdk.accept_license or false
    then
      cfg.androidSdk
    else
      throw ''
        programs.passenger.androidSdk: this Android SDK can't be used yet. nixpkgs' needs two settings of yours, where
        your pkgs are configured (NixOS' configuration with home-manager.useGlobalPkgs):

          nixpkgs.config.allowUnfree = true;
          nixpkgs.config.android_sdk.accept_license = true;

        The second accepts Google's Android SDK licence, so read it first.
        An SDK you installed yourself needs neither: give its folder, as "/home/me/Android/Sdk".
      '';
  given =
    lib.optionalAttrs (cfg.dotnetSdk != null) { inherit (cfg) dotnetSdk; }
    // lib.optionalAttrs (androidSdk != null) { inherit androidSdk; }
    // lib.optionalAttrs (cfg.jdk != null) { javaSdk = cfg.jdk; }
    // lib.optionalAttrs (cfg.environment != { }) { inherit (cfg) environment; }
    // lib.optionalAttrs (cfg.extraPackages != [ ]) { inherit (cfg) extraPackages; };
in
{
  # Overridden only where something is given, so what a package of the person's own was given before is kept.
  package = if given == { } then cfg.package else cfg.package.override given;

  options = {
    enable = lib.mkEnableOption "Passenger, an IDE for C# and .NET";

    package = lib.mkOption {
      type = lib.types.package;
      default = flake.packages.${pkgs.stdenv.hostPlatform.system}.passenger-ide;
      defaultText = lib.literalExpression "passenger.packages.\${system}.passenger-ide";
      description = "The Passenger package to install.";
    };

    dotnetSdk = lib.mkOption {
      type = installation;
      default = null;
      example = lib.literalExpression "pkgs.dotnetCorePackages.combinePackages [ pkgs.dotnet-sdk_10 pkgs.dotnet-sdk_11 ]";
      description = ''
        The .NET SDK Passenger takes, given as DOTNET_ROOT unless you set that yourself, before any SDK on your PATH.
        A package: a nixpkgs SDK, several combined, or one built with workloads in it (its dotnet at its top or in
        share/dotnet). Or the absolute path, as a string, of the folder holding an installation's dotnet, such as
        "/home/me/.dotnet", taken as given and never copied into the store. Without it or an SDK on your login shell's
        PATH, Passenger finds none, as NixOS puts none where .NET's installers would.
      '';
    };

    androidSdk = lib.mkOption {
      type = installation;
      default = null;
      example = lib.literalExpression "(pkgs.androidenv.composeAndroidPackages { platformVersions = [ \"36\" ]; }).androidsdk";
      description = ''
        The Android SDK the Android workload builds with, given as ANDROID_HOME unless you set that yourself: a package
        (nixpkgs' androidenv, or one with the SDK at its top or in share/android-sdk), or the absolute path of the SDK's
        folder, as a string. Without it the workload looks in its usual places in your home folder.

        nixpkgs' SDK needs `nixpkgs.config.allowUnfree = true` and, to accept Google's licence,
        `nixpkgs.config.android_sdk.accept_license = true`. A path needs neither.
      '';
    };

    jdk = lib.mkOption {
      type = installation;
      default = null;
      example = lib.literalExpression "pkgs.jdk17_headless";
      description = ''
        The JDK the Android workload builds with, given as JAVA_HOME unless you set that yourself: a package, or the
        absolute path of the JDK's folder, as a string. Without it the workload looks in its usual places.
      '';
    };

    environment = lib.mkOption {
      type = lib.types.attrsOf (lib.types.coercedTo lib.types.package toString lib.types.str);
      default = { };
      example = lib.literalExpression "{ GODOT_BIN = lib.getExe pkgs.godot-mono; }";
      description = ''
        Any other variables Passenger and everything it runs (builds, the terminal) take where your login shell sets none,
        each a package or a string. dotnetSdk, androidSdk and jdk set theirs by themselves; one named here goes before them.
      '';
    };

    extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      example = lib.literalExpression "[ pkgs.nodejs pkgs.docker-client ]";
      description = ''
        Packages whose programs Passenger and everything it runs find after those on your own PATH, without installing
        them for you. Passenger takes its PATH from your login shell, so startup files that replace the PATH they are
        given, rather than add to it, lose these: install them as your own packages there.
      '';
    };
  };
}
