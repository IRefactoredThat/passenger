# Passenger for Nix: the release's own Linux archive (the one the AUR's passenger-ide-bin and install.sh take), nothing
# built again, its ELF files patched to find their libraries in the store. DuckDB's engine, which a release downloads the
# first time a DuckDB connection opens, is carried beside the app, where Passenger loads it from first. The copy names Nix
# as what updates it (app/package-manager), so it never offers an update of its own. nix/sources.json names the release
# and its sums; tools/package-managers.sh writes it.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  # What the app's native parts link with.
  fontconfig,
  freetype,
  icu,
  krb5,
  openssl,
  zlib,
  # What Avalonia and .NET load as they run.
  libGL,
  libICE,
  libSM,
  libX11,
  libXcursor,
  libXext,
  libXi,
  libXrandr,
  libXrender,
  libxkbcommon,
  vulkan-loader,
  wayland,
  # Programs Passenger runs.
  git,
  # The HTML preview's web view (Avalonia.Controls.WebView on WebKitGTK).
  glib,
  gtk3,
  libsoup_3,
  webkitgtk_4_1,
  withHtmlPreview ? true,
  # The .NET SDK Passenger takes where the person names none: a nixpkgs dotnet-sdk, dotnetCorePackages.combinePackages of
  # several, or an installation of one's own with workloads in it, its dotnet at its top or under share/dotnet; or a
  # string, the absolute path of the folder holding a dotnet outside the store, which no build can look into; null leaves
  # it to their own, on the PATH or DOTNET_ROOT. Never named dotnet-sdk: callPackage would fill that with nixpkgs' own
  # default SDK, whatever the default here says.
  dotnetSdk ? null,
  # The Android SDK and the JDK the Android workload builds with, given as ANDROID_HOME and JAVA_HOME, each a package or a
  # path as dotnetSdk is; null leaves them to the places the workload looks in. Never named jdk, which callPackage would
  # fill with nixpkgs' own.
  androidSdk ? null,
  javaSdk ? null,
  # Any other variables Passenger and what it runs take where the login shell sets none; one named here goes before what
  # the three above give.
  environment ? { },
  # Packages whose programs Passenger and what it runs find after those on the person's own PATH.
  extraPackages ? [ ],
  # What the copy says updates it, in Passenger's About and where it would offer an update.
  packageManager ? "Nix",
}:

let
  sources = lib.importJSON ./sources.json;
  inherit (sources) version;
  system = stdenv.hostPlatform.system;
  source = sources.${system} or (throw "Passenger's releases carry no Linux archive for ${system}");
  files = "https://github.com/Zaneris/passenger/releases/download/v${version}";
  app = "io.github.zaneris.passenger";

  # A variable naming the folder of an installation, set only where unset: the login shell's variables replace those
  # Passenger starts with (its PATH too), but one the shell doesn't set is kept. A package's folder is the first of
  # `folders` that has one of `holds`, looked for as this builds; a path outside the store, which no build can look into,
  # is taken as given.
  installation =
    {
      argument,
      given,
      variable,
      folders,
      holds,
    }:
    if given == null then
      ""
    else if !(lib.isDerivation given || lib.isStorePath given) then
      "wrapperArgs+=(--set-default ${variable} ${lib.escapeShellArg given})"
    else
      ''
        found=
        for held in ${
          lib.escapeShellArgs (lib.concatMap (folder: map (file: "${given}/${folder}|${file}") holds) folders)
        }; do
          if [ -z "$found" ] && [ -e "''${held%%|*}/''${held#*|}" ]; then
            found=$(realpath -s "''${held%%|*}")
          fi
        done
        if [ -z "$found" ]; then
          echo "${argument}: ${given} has no ${lib.concatStringsSep " or " holds}, in ${lib.concatStringsSep ", " folders}" >&2
          exit 1
        fi
        wrapperArgs+=(--set-default ${variable} "$found")
      '';
  installations = lib.concatMapStringsSep "\n" installation [
    {
      argument = "dotnetSdk";
      given = dotnetSdk;
      variable = "DOTNET_ROOT";
      folders = [
        "share/dotnet"
        "."
      ];
      holds = [ "dotnet" ];
    }
    {
      argument = "androidSdk";
      given = androidSdk;
      variable = "ANDROID_HOME";
      folders = [
        "libexec/android-sdk"
        "share/android-sdk"
        "."
      ];
      holds = [
        "platforms"
        "platform-tools"
        "cmdline-tools"
      ];
    }
    {
      argument = "javaSdk";
      given = javaSdk;
      variable = "JAVA_HOME";
      folders = [
        "lib/openjdk"
        "."
      ];
      holds = [ "bin/javac" ];
    }
  ];
  programs = lib.makeBinPath ([ git ] ++ extraPackages);
  environmentArgs = lib.concatStringsSep " " (
    lib.mapAttrsToList (
      name: value: "--set-default ${lib.escapeShellArg name} ${lib.escapeShellArg (toString value)}"
    ) environment
  );

  # Loaded by name as the app runs (P/Invoke, dlopen): dlopen searches the RUNPATH of the file that calls it (libcoreclr,
  # .NET's native shims), so these go on every patched file's, never LD_LIBRARY_PATH, which every program Passenger starts
  # (a build, the terminal's shell) would inherit.
  loaded = [
    fontconfig
    freetype
    icu
    krb5
    openssl
    zlib
    libGL
    libICE
    libSM
    libX11
    libXcursor
    libXext
    libXi
    libXrandr
    libXrender
    libxkbcommon
    vulkan-loader
    wayland
  ]
  ++ lib.optionals withHtmlPreview [
    glib
    gtk3
    libsoup_3
    webkitgtk_4_1
  ];
in
stdenv.mkDerivation {
  pname = "passenger-ide";
  inherit version;

  srcs = [
    (fetchurl {
      url = "${files}/Passenger-${source.rid}.tar.gz";
      sha256 = source.app;
    })
    (fetchurl {
      url = "${files}/Passenger-duckdb-${source.rid}.tar.gz";
      sha256 = source.duckdb;
    })
  ];

  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [ stdenv.cc.cc.lib ] ++ loaded;

  # .NET's LTTng provider is loaded only where LTTng is installed, and passed over without it.
  autoPatchelfIgnoreMissingDeps = [ "liblttng-ust.so.*" ];

  # The debug relays are loaded by apps on Android devices, never here: patched for this system they'd load nowhere.
  dontAutoPatchelf = true;
  # .NET's native files and ReadyToRun images are carried as their makers built them.
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    lib=$out/lib/passenger
    mkdir -p $lib $out/bin
    cp -R passenger/app $lib/app
    install -m755 passenger/passenger $lib/passenger
    install -m755 libduckdb.so $lib/app/libduckdb.so
    printf '%s\n' ${lib.escapeShellArg packageManager} > $lib/app/package-manager

    wrapperArgs=()
    ${installations}
    makeWrapper $lib/app/Passenger $out/bin/passenger-ide \
      --suffix PATH : ${programs} ${environmentArgs} "''${wrapperArgs[@]}"

    install -Dm644 passenger/${app}.desktop $out/share/applications/${app}.desktop
    install -Dm644 passenger/${app}.png $out/share/icons/hicolor/256x256/apps/${app}.png
    install -Dm644 passenger/${app}.svg $out/share/icons/hicolor/scalable/apps/${app}.svg
    install -Dm644 passenger/${app}.xml $out/share/mime/packages/${app}.xml
    install -Dm644 passenger/app/LICENSE.txt $out/share/licenses/passenger-ide/LICENSE.txt
    install -Dm644 passenger/app/THIRD-PARTY-NOTICES.txt $out/share/licenses/passenger-ide/THIRD-PARTY-NOTICES.txt

    runHook postInstall
  '';

  postFixup = ''
    elves=$(find $out/lib/passenger -path $out/lib/passenger/app/debugger/relay -prune -o -type f -print)
    autoPatchelf $elves
    for elf in $elves; do
      if isELF "$elf"; then
        patchelf --add-rpath ${lib.makeLibraryPath loaded} "$elf"
      fi
    done
  '';

  meta = {
    description = "IDE for C# and .NET";
    homepage = "https://passenger-ide.net";
    changelog = "https://github.com/Zaneris/passenger/releases/tag/v${version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "passenger-ide";
  };
}
