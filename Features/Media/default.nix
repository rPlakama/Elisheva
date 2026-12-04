{
  config,
  pkgs,
  lib,
  ...
}: let
  featureCall = config.features;
in {
  # Music-library tooling only makes sense on hosts actually running media services.
  environment.systemPackages = lib.mkIf featureCall.mediaPermissions.enable (
    with pkgs; [
      exiftool
      ffmpeg-full
      opustags
      opus-tools
      flac2all
      imagemagick
    ]
  );
}
