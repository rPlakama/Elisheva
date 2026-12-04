{
  config,
  lib,
  ...
}:
let
  cfg = config.features.mediaPermissions;
  user = config.core.user;
  hasContainers = cfg.containers != { };
  base_path = "/media";
  mediaFolders = [
    "films"

    "music"
    "music/library"
    "music/downloads"

    "literature"
    "literature/novels"
    "literature/books"
    "literature/articles"
    "literature/mangas"
    "literature/studies"

    "downloads"
    "series"
    "torrents"
  ];
  allMediaPaths = map (f: "${base_path}/${f}") mediaFolders;
  allWritableServices =
    cfg.writableServices ++ map (name: "docker-${name}") (builtins.attrNames cfg.containers);
in
{
  options.features.mediaPermissions = {
    enable = lib.mkEnableOption "Shared media folders and group permissions";
    gid = lib.mkOption {
      type = lib.types.int;
      default = 2000;
      description = "GID of the shared media group";
    };
    writableServices = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Systemd services that need ReadWritePaths on all media folders";
    };
    containers = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule (
          { name, ... }:
          {
            options = {
              user = lib.mkOption {
                type = lib.types.str;
                default = name;
                description = "System user name running the container";
              };
              uid = lib.mkOption {
                type = lib.types.int;
                description = "Fixed UID for the container user";
              };
              image = lib.mkOption {
                type = lib.types.str;
                description = "OCI image reference";
              };
              port = lib.mkOption {
                type = lib.types.port;
                description = "Host localhost port exposed to Nginx";
              };
              containerPort = lib.mkOption {
                type = lib.types.port;
                description = "Port listened inside the container";
              };
              dataDir = lib.mkOption {
                type = lib.types.str;
                description = "Host state directory for container data";
              };
              dataDirMode = lib.mkOption {
                type = lib.types.str;
                default = "0750";
                description = "Permissions mode for dataDir and extraDataDirs";
              };
              extraDataDirs = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [ ];
                description = "Subdirectories created under dataDir";
              };
              volumes = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                description = "Container volume bind mounts";
              };
              environment = lib.mkOption {
                type = lib.types.attrsOf lib.types.str;
                default = { };
                description = "Extra container environment variables (TZ is added automatically)";
              };
              extraOptions = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [ ];
                description = "Additional OCI runtime flags";
              };
              gpu = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = "Pass /dev/dri and video/render groups to the container";
              };
              proxyName = lib.mkOption {
                type = lib.types.str;
                default = name;
                description = "Subdomain key registered in features.unifiedDNS.proxyServices";
              };
              icon = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = "Homepage dashboard icon slug";
              };
              description = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = "Homepage dashboard description";
              };
            };
          }
        )
      );
      default = { };
      description = "Media OCI containers with shared media group, tmpfiles, preservation, GPU passthrough, and reverse proxy wiring";
    };
  };

  config = lib.mkIf (cfg.enable || hasContainers) {
    users.groups.media.gid = cfg.gid;

    users.users = lib.mkMerge [
      { ${user}.extraGroups = [ "media" ]; }
      (lib.mapAttrs' (
        _: c:
        lib.nameValuePair c.user {
          isSystemUser = true;
          group = "media";
          uid = c.uid;
          extraGroups = lib.optionals c.gpu [
            "video"
            "render"
          ];
        }
      ) cfg.containers)
    ];

    systemd.tmpfiles.rules =
      (builtins.concatMap (folder: [
        "d ${base_path}/${folder} 2775 nobody media - -"
        "z ${base_path}/${folder} 2775 nobody media - -"
        "A ${base_path}/${folder} - - - - g:media:rwx"
        "A+ ${base_path}/${folder} - - - - d:g:media:rwx"
      ]) mediaFolders)
      ++ (builtins.concatMap (
        c:
        [ "d ${c.dataDir} ${c.dataDirMode} ${c.user} media -" ]
        ++ map (sub: "d ${c.dataDir}/${sub} ${c.dataDirMode} ${c.user} media -") c.extraDataDirs
      ) (builtins.attrValues cfg.containers));

    systemd.services = lib.mkMerge (
      map (svc: {
        ${svc}.serviceConfig.ReadWritePaths = allMediaPaths;
      }) allWritableServices
    );

    features = lib.mkIf hasContainers {
      preservation.system.directories = map (c: c.dataDir) (builtins.attrValues cfg.containers);

      unifiedDNS.proxyServices = lib.mapAttrs' (
        _: c:
        lib.nameValuePair c.proxyName {
          inherit (c) port icon description;
        }
      ) cfg.containers;

      virtualization.containers = lib.mapAttrs (
        _: c:
        {
          inherit (c) image volumes;
          user = "${toString c.uid}:${toString cfg.gid}";
          ports = [ "127.0.0.1:${toString c.port}:${toString c.containerPort}" ];
          environment = {
            TZ = config.time.timeZone;
          } // c.environment;
          devices = lib.optionals c.gpu [ "/dev/dri:/dev/dri" ];
          extraOptions =
            lib.optionals c.gpu [
              "--group-add"
              (toString config.ids.gids.video)
              "--group-add"
              (toString config.ids.gids.render)
            ]
            ++ c.extraOptions;
        }
      ) cfg.containers;
    };
  };
}
