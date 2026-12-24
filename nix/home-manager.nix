# Passenger for a Home Manager user: the package, and its settings and Vim mode's mappings written into the state folder
# Passenger keeps on Linux ($XDG_DATA_HOME/Passenger, else ~/.local/share/Passenger).
#
# settings.json is a link into the store by default, so the settings are exactly the ones declared: Passenger writes a
# setting through a link to its target, and with the store's file read-only a change made in Settings holds only until
# Passenger ends (its log says the write failed). With mutableSettings the declared settings are merged into a file of
# the person's own at each activation instead, so Settings' changes to anything else are kept.
flake: {
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.passenger;
  shared = import ./options.nix flake {inherit cfg lib pkgs;};
  shipped = import ./themes.nix flake;
  json = pkgs.formats.json {};
  state = "${config.xdg.dataHome}/Passenger";

  # The declared themes as a folder Passenger reads as a theme source (docs/themes.md). It keeps its own copy of a chosen
  # theme for each source, so a theme changed here is taken up by its new store path.
  themeSource = let
    files = lib.imap0 (index: name: {
      name = "theme-${toString index}.json";
      path = json.generate "passenger-theme.json" (
        {
          format = 1;
          inherit name;
        }
        // cfg.themes.${name}
      );
    }) (lib.attrNames cfg.themes);
    list = {
      name = "passenger-themes.json";
      path = json.generate "passenger-themes.json" {
        format = 1;
        themes = map (file: file.name) files;
      };
    };
  in
    # Copied, not linked, so each file lies inside the folder as the format asks.
    "${pkgs.runCommandLocal "passenger-themes" {} ''
      mkdir $out
      ${lib.concatMapStringsSep "\n" (file: "cp ${file.path} $out/${file.name}") ([list] ++ files)}
    ''}";

  settings =
    lib.optionalAttrs (cfg.theme != null) {
      look = {
        source =
          if cfg.themes ? ${cfg.theme}
          then themeSource
          else shipped.${cfg.theme};
        name = cfg.theme;
      };
    }
    // cfg.settings
    // lib.optionalAttrs (cfg.themes != {}) {
      themeSources = [themeSource] ++ cfg.settings.themeSources or [];
    };
  declared = json.generate "passenger-settings.json" settings;

  # A file of its own says the version its settings are written for (AppSettings.Upgrades' count): with none, Passenger
  # upgrades it from the first, which drops what earlier versions wrote unasked, a code size of 13 say. A file of the
  # person's keeps its own version.
  whole = json.generate "passenger-settings.json" ({version = 6;} // settings);

  # The declared settings over the file as it stands (a link a declarative generation left taken as none), written beside
  # it and moved into place, as Passenger writes it.
  merge = pkgs.writeShellScript "passenger-merge-settings" ''
    set -eu
    settings="$1/settings.json"
    mkdir -p "$1"
    if [ -f "$settings" ] && [ ! -L "$settings" ]; then
      ${lib.getExe pkgs.jq} -s '.[0] * .[1]' "$settings" ${declared} > "$settings.nix"
    else
      cp ${whole} "$settings.nix"
    fi
    chmod 600 "$settings.nix"
    mv -f "$settings.nix" "$settings"
  '';
in {
  options.programs.passenger =
    shared.options
    // {
      settings = lib.mkOption {
        type = lib.types.submodule {freeformType = json.type;};
        default = {};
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
          written while this is empty and no theme is declared.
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

      themes = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {freeformType = json.type;});
        default = {};
        example = lib.literalExpression ''
          {
            "Square Dracula" = {
              vscode = {
                id = "dracula-theme.theme-dracula";
                theme = "Dracula Theme";
              };
              tokens.ControlRadius = 0;
            };
          }
        '';
        description = ''
          Themes Passenger's Settings offer, by name, each in Passenger's theme format (docs/themes.md in its repository)
          without `format` and `name`, which are filled in. One over a VS Code theme by its Open VSX id is downloaded by
          Passenger when first used, and kept.
        '';
      };

      theme = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "Square Dracula";
        description = ''
          The name of the theme Passenger wears: one of `themes`, or one Passenger offers by itself (Cubicle, Harbour,
          Nocturne, …; the flake's `lib.themes` lists them), downloaded when first worn where it isn't carried. Null leaves
          Passenger's own, or the one `settings.look` names, which takes a theme from any other source.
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

      claudeCode.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        example = true;
        description = ''
          Whether Claude Code is given Passenger's tools (its MCP server, `passenger-ide --mcp-attach`) in every folder,
          working through the window open there. It goes through Home Manager's `programs.claude-code`, which this turns on
          and which installs the `claude` command: nixpkgs' package, which is unfree, unless `programs.claude-code.package`
          names another. Set `programs.claude-code.package` to null to keep a Claude Code installed some other way.

          Passenger still asks before it lets an agent in; `settings.mcpServer = true` lets every agent in without asking.
        '';
      };
    };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.theme == null || (shipped // cfg.themes) ? ${cfg.theme};
        message = ''
          programs.passenger.theme is "${toString cfg.theme}", which is none of:
          ${lib.concatStringsSep ", " (lib.attrNames (shipped // cfg.themes))}.
          Declare another in programs.passenger.themes, or name its source in settings.look.
        '';
      }
    ];

    home.packages = [shared.package];

    # Named by the package these options make and linked anew by each generation, so it is always the one installed.
    # Passenger's own Connect would write the store's path into ~/.claude.json, where it goes stale.
    programs.claude-code = lib.mkIf cfg.claudeCode.enable {
      enable = lib.mkDefault true;
      mcpServers.passenger = {
        command = lib.getExe shared.package;
        args = ["--mcp-attach"];
      };
    };

    xdg.dataFile = {
      "Passenger/settings.json" = lib.mkIf (settings != {} && !cfg.mutableSettings) {
        source = whole;
      };
      "Passenger/vimrc" = lib.mkIf (cfg.vimrc != null) {text = cfg.vimrc;};
    };

    home.activation.passengerSettings = lib.mkIf (settings != {} && cfg.mutableSettings) (
      lib.hm.dag.entryAfter ["linkGeneration"] ''
        run ${merge} ${lib.escapeShellArg state}
      ''
    );
  };
}
