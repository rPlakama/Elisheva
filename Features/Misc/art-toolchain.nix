{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  featureCall = config.features;
  kritaWayland = pkgs.symlinkJoin {
    name = "krita-wayland";
    paths = [ pkgs.krita ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/krita \
        --set-default QT_QPA_PLATFORM wayland
    '';
  };
in
{

  imports = [
    inputs.nix-craftapps.nixosModules.default
  ];
  options.features.art-toolchain.enable = lib.mkEnableOption "Art-tool kit";

  config = lib.mkIf featureCall.art-toolchain.enable {
    environment.systemPackages = [
      kritaWayland
      pkgs.blender
    ];
    programs.craftapps = {
      enable = true;
      apps = {
        photocraft.enable = true;
        vectorcraft.enable = true;
      };
    };
  };
}
