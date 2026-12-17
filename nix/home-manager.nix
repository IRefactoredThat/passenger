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
    home.packages = [ cfg.package ];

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
