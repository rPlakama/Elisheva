{
  config,
  lib,
  ...
}:
let
  featureCall = config.features;
  dataDir = "/var/lib/unmanic";
  unmanicUid = 2001;
  mediaGid = featureCall.mediaPermissions.gid;
in
{
  options.features.unmanic.enable = lib.mkEnableOption "Unmanic transcoding service (OCI container)";

  config = lib.mkIf featureCall.unmanic.enable {
    features.mediaPermissions.containers.unmanic = {
      uid = unmanicUid;
      image = "josh5/unmanic:latest";
      port = 8226;
      containerPort = 8888;
      inherit dataDir;
      extraDataDirs = [
        "config"
        "cache"
      ];
      volumes = [
        "${dataDir}/config:/config"
        "/media:/library"
        "${dataDir}/cache:/tmp/unmanic"
      ];
      environment = {
        PUID = toString unmanicUid;
        PGID = toString mediaGid;
      };
      icon = "sh-unmanic";
      description = "Library optimiser for media transcoding";
    };
  };
}
