# Passenger on Nix

The flake at the repository's root installs Passenger on Linux (x86-64 and Arm64) from the release's own archive,
patched for the store, and lets you declare its settings.

```sh
nix run github:Zaneris/passenger                 # try it
nix profile install github:Zaneris/passenger     # install it for yourself
```

Passenger installed this way names Nix as what updates it and never offers an update of its own: move the flake input
(`nix flake update passenger`) to take a new release. It runs whatever .NET SDK is on your PATH, as the other packages
do; add one (`dotnet-sdk_10`, `dotnet-sdk_11`, or `dotnetCorePackages.combinePackages [ … ]`) beside it. Node.js serves
the web languages and is likewise yours to add.

## Home Manager

```nix
{
  inputs.passenger.url = "github:Zaneris/passenger";

  # in your Home Manager configuration's modules:
  imports = [ inputs.passenger.homeModules.default ];

  programs.passenger = {
    enable = true;
    settings = {
      theme = "Dark";
      editorFontFamily = "JetBrains Mono";
      editorFontSize = 14;
      vimMode = true;
    };
    vimrc = ''
      inoremap jk <Esc>
    '';
  };
}
```

`settings` is Passenger's `settings.json`: each key a property of `AppSettings` (src/Passenger.App/Settings/AppSettings.cs)
in camelCase, an enum by its name. The `settings.json` Passenger writes in
`~/.local/share/Passenger` after a change in Settings shows the names and values to copy.

By default the file is a read-only link into the store, so it holds exactly what you declared; a change made in Settings
lasts until Passenger ends. With `mutableSettings = true` the file stays yours: each activation merges what you declared
over it, and Settings keeps everything else.

## NixOS

```nix
{
  imports = [ inputs.passenger.nixosModules.default ];
  programs.passenger.enable = true;
}
```

This puts Passenger, its menu entry, icons and file types on the system for every user; each person's settings stay
theirs, through Home Manager. `overlays.default` adds `pkgs.passenger-ide` instead, for a configuration of your own.

## Options of the package

`passenger-ide.override { withHtmlPreview = false; }` leaves out WebKitGTK, and the HTML preview with it.

## A new release

`nix/sources.json` names the release and its sums. It is written only by `tools/package-managers.sh`; once a release is
published, `release.yml`'s Nix job opens a pull request moving it to that release. Merge it; `nix flake update`
moves nixpkgs whenever you like.
