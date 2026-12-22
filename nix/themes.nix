# The themes Passenger offers by itself, each by its name with the source its settings keep it under
# (src/Passenger.App/Theme/ThemeSources.cs): the ones it carries, and its themes repository's, which it downloads when one is
# first worn. Read from the flake's inputs as Nix evaluates, so an option's type can take the names with no pkgs.
flake:
let
  inherit (flake.inputs.nixpkgs) lib;
  from =
    source: folder:
    map (
      file: lib.nameValuePair (lib.importJSON "${folder}/${file}").name source
    ) (lib.importJSON "${folder}/passenger-themes.json").themes;
in
lib.listToAttrs (
  from "built-in" "${flake}/src/Passenger.App/Theme/BuiltIn"
  ++ from "Zaneris/passenger-themes" flake.inputs.passenger-themes
)
