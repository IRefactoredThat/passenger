# Passenger for a Home Manager user: the package, and its settings and Vim mode's mappings written into the state folder
# Passenger keeps on Linux ($XDG_DATA_HOME/Passenger, else ~/.local/share/Passenger).
#
# settings.json is a link into the store by default, so the settings are exactly the ones declared: Passenger writes a
# setting through a link to its target, and with the store's file read-only a change made in Settings holds only until
# Passenger ends (its log says the write failed). With mutableSettings the declared settings are merged into a file of
# the person's own at each activation instead, so Settings' changes to anything else are kept.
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
  json = pkgs.formats.json { };
  state = "${config.xdg.dataHome}/Passenger";
  declared = json.generate "passenger-settings.json" cfg.settings;

  # The declared settings over the file as it stands (a link a declarative generation left taken as none), written beside
  # it and moved into place, as Passenger writes it.
  merge = pkgs.writeShellScript "passenger-merge-settings" ''
    set -eu
    settings="$1/settings.json"
    mkdir -p "$1"
    if [ -f "$settings" ] && [ ! -L "$settings" ]; then
      ${lib.getExe pkgs.jq} -s '.[0] * .[1]' "$settings" ${declared} > "$settings.nix"
    else
      cp ${declared} "$settings.nix"
    fi
    chmod 600 "$settings.nix"
    mv -f "$settings.nix" "$settings"
  '';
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

    settings = lib.mkOption {
      type = lib.types.submodule { freeformType = json.type; };
      default = { };
      example = lib.literalExpression ''
        {
          theme = "Dark";
          editorFontFamily = "JetBrains Mono";
          editorFontSize = 14;
          vimMode = true;
        }
      '';
      description = ''
        Passenger's settings, written as its settings.json: each key is a property of Passenger's AppSettings in camelCase,
        an enum by its name, as Passenger itself writes the file. A key left out takes Passenger's default. Nothing is
        written while this is empty.
      '';
    };

    mutableSettings = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether settings.json stays a file of your own that Passenger's Settings can change, the declared settings
        merged over it at each activation, rather than a read-only link holding exactly the declared settings.
      '';
    };

    vimrc = lib.mkOption {
      type = lib.types.nullOr lib.types.lines;
      default = null;
      example = ''
        inoremap jk <Esc>
        nnoremap <Space>w :w<CR>
      '';
      description = "Vim mode's mappings, written as the vimrc in Passenger's state folder.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ package ];

    xdg.dataFile = {
      "Passenger/settings.json" = lib.mkIf (cfg.settings != { } && !cfg.mutableSettings) {
        source = declared;
      };
      "Passenger/vimrc" = lib.mkIf (cfg.vimrc != null) { text = cfg.vimrc; };
    };

    home.activation.passengerSettings = lib.mkIf (cfg.settings != { } && cfg.mutableSettings) (
      lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        run ${merge} ${lib.escapeShellArg state}
      ''
    );
  };
}
