{
  lib,
  stdenvNoCC,
  fetchurl,
  fetchFromGitHub,
  nodejs_24,
  buildFHSEnv,
  makeDesktopItem,
  writeShellScript,
}:
let
  pname = "phoenix-discord";
  version = "2.0.102043";
  distroHash = "sha256-fXfDs5P2GUH5KkLZlkWxnEO3BdRQd2Vw7HzgqCXeY2Q=";

  distro = fetchurl {
    url = "https://development.dl2.discordapp.net/distro/phoenix/development/linux/x64/${version}/full.distro";
    hash = distroHash;
  };

  patcher = fetchFromGitHub {
    owner = "Vendicated";
    repo = "DiscordPhoenixPatcher";
    rev = "3422a81ddeac63ddc6bef7f18d963556732fdd9e";
    hash = "sha256-Nqv2WrIR9jcQlllRlSkriD5BC88u1P8bAq5aAn8RRBI=";
  };

  app = stdenvNoCC.mkDerivation {
    pname = "${pname}-unwrapped";
    inherit version;

    src = distro;

    nativeBuildInputs = [ nodejs_24 ];

    dontUnpack = true;
    dontFixup = true;

    buildPhase = ''
      runHook preBuild
      node ${patcher}/scripts/patchDesktop.ts \
        --input ${distro} \
        --sha256 '${distroHash}' \
        --platform linux \
        --architecture x64 \
        --output app
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out/opt/${pname}
      cp -a app/. $out/opt/${pname}/
      runHook postInstall
    '';

    meta.platforms = [ "x86_64-linux" ];
  };

  desktopItem = makeDesktopItem {
    name = pname;
    desktopName = "Discord Phoenix";
    exec = "${pname} %U";
    icon = pname;
    startupWMClass = "DiscordDevelopment";
    genericName = "Internet Messenger";
    comment = "Official Discord Phoenix development build";
    keywords = [
      "discord"
      "phoenix"
      "chat"
    ];
    categories = [
      "Network"
      "InstantMessaging"
      "Chat"
    ];
    mimeTypes = [ "x-scheme-handler/discord" ];
  };
in
buildFHSEnv {
  inherit pname version;

  executableName = pname;

  targetPkgs =
    pkgs:
    with pkgs;
    [
      alsa-lib
      at-spi2-atk
      at-spi2-core
      atk
      cairo
      cups
      dbus
      expat
      fontconfig
      freetype
      gdk-pixbuf
      glib
      gtk3
      libGL
      libappindicator
      libdbusmenu
      libdrm
      libgbm
      libglvnd
      libnotify
      libpulseaudio
      libuuid
      libva
      libx11
      libxcb
      libxcomposite
      libxcursor
      libxdamage
      libxext
      libxfixes
      libxi
      libxkbcommon
      libxrandr
      libxrender
      libxscrnsaver
      libxshmfence
      libxtst
      nspr
      nss
      pango
      pciutils
      pipewire
      systemdLibs
      wayland
      vulkan-loader
      (lib.getLib stdenv.cc.cc)
    ];

  runScript = writeShellScript "${pname}-launch" ''
    if [ -n "''${NIXOS_OZONE_WL:-}" ] && [ -n "''${WAYLAND_DISPLAY:-}" ]; then
      set -- --ozone-platform=wayland --enable-features=WaylandWindowDecorations --enable-wayland-ime=true "$@"
    fi
    exec ${app}/opt/${pname}/bin/discord-phoenix "$@"
  '';

  extraInstallCommands = ''
    install -Dm644 ${desktopItem}/share/applications/${pname}.desktop $out/share/applications/${pname}.desktop
    install -Dm644 ${./phoenix-discord.svg} $out/share/icons/hicolor/scalable/apps/${pname}.svg
  '';

  meta = {
    description = "Patched official Discord Phoenix development build";
    homepage = "https://github.com/Vendicated/DiscordPhoenixPatcher";
    mainProgram = pname;
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
  };
}
