{
  lib,
  appimageTools,
  fetchurl,
  pkgs,
}:
let
  pname = "nx2saria";
  version = "0.30.0";

  src = fetchurl {
    url = "https://github.com/Larbaco/NX2Saria/releases/download/v${version}/NX2Saria-Linux-${version}-x86_64.AppImage";
    hash = "sha256-bwKgS5FjSea7TtPACefZvj4aZD0RU7XDf/O1/WKJbZk=";
  };

  appimageContents = appimageTools.extract {
    inherit pname version src;
    postExtract = ''
      substituteInPlace $out/nx2saria.desktop \
        --replace-fail 'Exec=AppRun' 'Exec=nx2saria' \
        --replace-fail 'Terminal=true' 'Terminal=false'
      substituteInPlace $out/usr/kit/tools/appimage_install.py \
        --replace-fail 'def _write_desktop(root, apps):' $'def _write_desktop(root, apps):\n    return' \
        --replace-fail "subprocess.run(['kdialog', '--sorry', message, '--title', 'NX2Saria'])" "pass" \
        --replace-fail "subprocess.run(['zenity', '--warning', '--title=NX2Saria', f'--text={message}'])" "pass"
    '';
  };

  includePath = lib.makeSearchPathOutput "dev" "include" (
    with pkgs;
    [
      libopus
      libvpx
      dav1d
      zstd
      sdl3
      vulkan-headers
    ]
  );

  libraryPath = lib.makeLibraryPath (
    with pkgs;
    [
      vulkan-loader
      sdl3
      libopus
      libvpx
      dav1d
      zstd
      stdenv.cc.cc
      stdenv.cc.cc.lib
    ]
  );
in
appimageTools.wrapAppImage {
  inherit pname version;

  src = appimageContents;

  extraPkgs =
    pkgs: with pkgs; [
      # Toolchain required by tools/make_game.py & launcher/platform/linux.py
      clang
      lld
      binutils
      stdenv.cc.cc
      stdenv.cc.cc.lib

      # Libraries and headers required to build & run NX2Saria
      libopus
      libopus.dev
      libvpx
      libvpx.dev
      dav1d
      dav1d.dev
      zstd
      zstd.dev
      sdl3
      sdl3.dev
      vulkan-headers
      vulkan-loader

      # GUI / SDL3 / helper runtime dependencies
      libdecor
      fribidi
      libXft
      fontconfig
      freetype
      curl
    ];

  profile = ''
    export APPIMAGE="''${APPIMAGE:-${appimageContents}/AppRun}"
    export CPATH="${includePath}''${CPATH:+:$CPATH}"
    export LIBRARY_PATH="${libraryPath}''${LIBRARY_PATH:+:$LIBRARY_PATH}"
  '';

  extraInstallCommands = ''
    install -m 444 -D ${appimageContents}/nx2saria.desktop $out/share/applications/nx2saria.desktop
    install -m 444 -D ${appimageContents}/nx2saria.png $out/share/icons/hicolor/256x256/apps/nx2saria.png
  '';

  meta = {
    description = "Native recompilation of Zelda: Ocarina of Time (Switch 2), built from your own game copy, with a Vulkan renderer";
    homepage = "https://github.com/Larbaco/NX2Saria";
    mainProgram = "nx2saria";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
  };
}
