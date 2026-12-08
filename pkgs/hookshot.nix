{
  lib,
  appimageTools,
  fetchurl,
}:
let
  pname = "hookshot";
  version = "3.0.2";

  src = fetchurl {
    url = "https://github.com/ItsNotRexed/Hookshot/releases/download/v${version}/Hookshot-v${version}-x86_64.AppImage";
    hash = "sha256-XUzZqxpvBwSdi4hXcQ65VKbwR6bAZ5S1SfTOwaTo7qg=";
  };

  appimageContents = appimageTools.extract {
    inherit pname version src;
    postExtract = ''
      substituteInPlace $out/hookshot-builder.desktop \
        --replace-fail 'Exec=AppRun' 'Exec=hookshot'
    '';
  };
in
appimageTools.wrapAppImage {
  inherit pname version;

  src = appimageContents;

  extraInstallCommands = ''
    install -m 444 -D ${appimageContents}/hookshot-builder.desktop $out/share/applications/hookshot.desktop
    install -m 444 -D ${appimageContents}/hookshot.png $out/share/icons/hicolor/256x256/apps/hookshot.png
  '';

  meta = {
    description = "Native PC recompilation of The Legend of Zelda: Ocarina of Time (Switch 2 remake), built from your own game copy";
    homepage = "https://github.com/ItsNotRexed/Hookshot";
    mainProgram = "hookshot";
    license = lib.licenses.gpl3Plus;
    platforms = [ "x86_64-linux" ];
  };
}
