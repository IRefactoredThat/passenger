# Passenger on Nix

The flake at the repository's root installs Passenger on Linux (x86-64 and Arm64) from the release's own archive,
patched for the store, and lets you declare its settings.

```sh
nix run github:Zaneris/passenger                 # try it
nix profile install github:Zaneris/passenger     # install it for yourself
```

Passenger installed this way names Nix as what updates it and never offers an update of its own: move the flake input
(`nix flake update passenger`) to take a new release. It needs a .NET SDK, which NixOS doesn't put where .NET's
installers would: give one to the modules' `dotnetSdk` (`pkgs.dotnet-sdk_11`, or `dotnetCorePackages.combinePackages [ … ]`
for several). It is given as DOTNET_ROOT unless you set that yourself, and comes before an SDK on your PATH, which a
project takes only where its global.json asks for one the given SDK lacks. Without it, Passenger takes the SDK on your
login shell's PATH, and with neither finds none. Node.js serves the
web languages and is yours to add.

## Home Manager

```nix
{
  inputs.passenger.url = "github:Zaneris/passenger";

  # in your Home Manager configuration's modules:
  imports = [ inputs.passenger.homeModules.default ];

  programs.passenger = {
    enable = true;
    dotnetSdk = pkgs.dotnet-sdk_11;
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
  programs.passenger = {
    enable = true;
    dotnetSdk = pkgs.dotnet-sdk_11;
  };
}
```

This puts Passenger, its menu entry, icons and file types on the system for every user; each person's settings stay
theirs, through Home Manager. `overlays.default` adds `pkgs.passenger-ide` instead, for a configuration of your own.

## An SDK with workloads, and what they need

nixpkgs' SDKs carry no workloads (Android, iOS, MAUI, WebAssembly), and `dotnet workload install` can't write into the
store. An SDK built with its workloads in it, by your project's flake or your own configuration, goes in `dotnetSdk`
like any other: its `dotnet` may be at its top or in `share/dotnet`. What the workloads need besides goes in
`environment`, set for Passenger and everything it runs unless your login shell sets it itself:

```nix
programs.passenger = {
  enable = true;
  dotnetSdk = inputs.myapp.packages.${pkgs.stdenv.hostPlatform.system}.dotnet-sdk-with-workload;
  environment = {
    ANDROID_HOME = "${androidSdk}/share/android-sdk";
    JAVA_HOME = pkgs.jdk17_headless;
  };
};
```

A program they need on the PATH goes in your packages (`home.packages`, `environment.systemPackages`): Passenger takes
its PATH from your login shell.

## Options of the package

`passenger-ide.override { withHtmlPreview = false; }` leaves out WebKitGTK, and the HTML preview with it.
`passenger-ide.override { dotnetSdk = …; environment = { … }; }` gives it an SDK and variables, as the modules'
`dotnetSdk` and `environment` do.

## A new release

`nix/sources.json` names the release and its sums, and is written only by `tools/package-managers.sh`. Once a week, and by
hand, `.github/workflows/nix.yml` moves it to the latest published release and `flake.lock` to the newest nixpkgs, and
commits both once the package builds.
