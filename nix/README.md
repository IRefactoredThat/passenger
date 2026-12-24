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
for several), or the path of one you installed yourself. It is given as DOTNET_ROOT unless you set that yourself, and comes before an SDK on your PATH, which a
project takes only where its global.json asks for one the given SDK lacks. Without it, Passenger takes the SDK on your
login shell's PATH, and with neither finds none. Node.js serves the
web languages and is yours to add, in the modules' `extraPackages` or your own packages.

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

`themes` declares themes in Passenger's own format ([docs/themes.md](../docs/themes.md)), and `theme` names the one to wear:

```nix
programs.passenger = {
  theme = "Catppuccin Mocha";
  themes."Catppuccin Mocha".vscode = {
    id = "Catppuccin.catppuccin-vsc";
    theme = "Catppuccin Mocha";
  };
};
```

`theme` also takes the ones Passenger offers by itself, such as `"Harbour"`, with nothing to declare. The flake's `lib.themes`
lists their names and needs no `pkgs`, so an option of your own can be an enum of them.

### Claude Code

`claudeCode.enable` gives Claude Code Passenger's tools in every folder, through Home Manager's own `programs.claude-code`,
which it turns on and which installs the `claude` command:

```nix
programs.passenger = {
  enable = true;
  claudeCode.enable = true;
};
```

nixpkgs' Claude Code is unfree: allow it (`nixpkgs.config.allowUnfreePredicate`, or `allowUnfree`), or give another
package as `programs.claude-code.package`; null there installs none, for a `claude` you have some other way. Start a new
Claude Code session after activating, and `/mcp` lists Passenger.

Passenger asks before it lets an agent in. While `settings.json` is a read-only link, its answer Always for this folder
lasts only until Passenger ends; `settings.mcpServer = true` lets every agent in, everywhere, without asking.

Settings | Agents reads Claude Code's own files, not Home Manager's, so it may still offer to connect Claude Code: leave
that, as it would add Passenger a second time, by a store path that goes stale.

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

## An SDK of your own, and other programs

`dotnetSdk` takes a package, or the absolute path of the folder holding an installation's `dotnet`, as a string:

```nix
programs.passenger = {
  enable = true;
  dotnetSdk = "/home/me/.dotnet";
  extraPackages = [ pkgs.nodejs ];
};
```

A path is taken as given: nothing is copied into the store, and nothing checks that a `dotnet` is there. An SDK from
Microsoft's archives runs on NixOS only with `programs.nix-ld.enable` or the like.

`extraPackages` are found by Passenger and everything it runs, after the programs on your own PATH, without being
installed for you. Passenger takes its PATH from your login shell, so startup files that replace the PATH they are given,
rather than add to it, lose them; put them in `home.packages` or `environment.systemPackages` there.

## An SDK with workloads, and what they need

nixpkgs' SDKs carry no workloads (Android, iOS, MAUI, WebAssembly), and `dotnet workload install` can't write into the
store. An SDK built with its workloads in it, by your project's flake or your own configuration, goes in `dotnetSdk`
like any other: its `dotnet` may be at its top or in `share/dotnet`. The Android workload's SDK and JDK go in
`androidSdk` and `jdk`, each a package or a path as `dotnetSdk` is:

```nix
programs.passenger = {
  enable = true;
  dotnetSdk = inputs.myapp.packages.${pkgs.stdenv.hostPlatform.system}.dotnet-sdk-with-workload;
  androidSdk = (pkgs.androidenv.composeAndroidPackages { platformVersions = [ "36" ]; }).androidsdk;
  jdk = pkgs.jdk17_headless;
};
```

They reach Passenger and everything it runs as DOTNET_ROOT, ANDROID_HOME and JAVA_HOME, unless your login shell sets those
itself. nixpkgs' Android SDK needs its licence accepted (`nixpkgs.config.android_sdk.accept_license`) and unfree packages
allowed. Any other variable goes in `environment`, and a program needed on the PATH in `extraPackages` or your own packages.

A project whose flake has a development shell needs none of these: `nix develop -c passenger-ide .` starts Passenger with
that shell's variables and PATH, which go before the modules'.

## Options of the package

`passenger-ide.override { withHtmlPreview = false; }` leaves out WebKitGTK, and the HTML preview with it.
`dotnetSdk`, `androidSdk`, `environment` and `extraPackages` are arguments of the package too, given by `override`, and the
modules' `jdk` is its `javaSdk`.

## A new release

`nix/sources.json` names the release and its sums, and is written only by `tools/package-managers.sh`. Once a week, and by
hand, `.github/workflows/nix.yml` moves it to the latest published release and `flake.lock` to the newest nixpkgs, and
commits both once the package builds.
