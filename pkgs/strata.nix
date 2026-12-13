{
  lib,
  appimageTools,
  fetchurl,
}:
let
  pname = "strata";
  version = "0.2.29";

  src = fetchurl {
    url = "https://github.com/Niko1221/Strata/releases/download/v${version}/Strata-${version}-linux-x86_64.AppImage";
    hash = "sha256-MAt/MAjehkfO7PRvJl/iaASCa9U+CIBmCtfkbA72bds=";
  };

  appimageContents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapAppImage {
  inherit pname version;

  src = appimageContents;

  extraInstallCommands = ''
    install -m 444 -D ${appimageContents}/Strata.desktop $out/share/applications/strata.desktop
    substituteInPlace $out/share/applications/strata.desktop \
      --replace-fail 'Exec=strata-desktop' 'Exec=strata' \
      --replace-fail 'Icon=strata-desktop' 'Icon=strata'
    install -m 444 -D ${appimageContents}/strata-desktop.png \
      $out/share/icons/hicolor/512x512/apps/strata.png
  '';

  meta = {
    description = "Run powerful AI on your own computer: chat, code and work with images locally";
    homepage = "https://github.com/Niko1221/Strata";
    mainProgram = "strata";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
