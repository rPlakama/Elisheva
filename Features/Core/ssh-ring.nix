{
  config,
  lib,
  hosts ? { },
  ...
}:
let
  inherit (lib)
    mkOption
    mkIf
    mkDefault
    mkMerge
    types
    filter
    map
    trim
    toList
    unique
    hasAttr
    concatMap
    concatMapStringsSep
    elem
    all
    hasInfix
    hasPrefix
    concatStringsSep
    genAttrs
    ;

  user = config.core.user;
  currentHost = config.core.host;
  cfg = config.core.sshRing;

  normalizeKeys = k: if k == null then [ ] else filter (s: s != "") (map trim (toList k));

  requestedProviders = unique cfg.receive;
  knownProviders = filter (name: name != currentHost && hasAttr name hosts) requestedProviders;
  unknownProviders = filter (name: !(hasAttr name hosts)) requestedProviders;

  # Read only static key declarations from provider hosts to avoid recursion in mutual rings.
  literalKeysFor = name: normalizeKeys hosts.${name}.config.core.sshRing.key;
  sopsKeysFor = name: normalizeKeys hosts.${name}.config.core.sshRing.sopsKey;

  emptyProviders = filter (
    name: literalKeysFor name == [ ] && sopsKeysFor name == [ ]
  ) knownProviders;
  receivedLiteralKeys = unique (concatMap literalKeysFor knownProviders);
  receivedSopsKeys = unique (concatMap sopsKeysFor knownProviders);

  hasSopsKeys = receivedSopsKeys != [ ];
  sopsTemplateName = "ssh-ring-${user}";

  hasAuthorizedKeys =
    receivedLiteralKeys != [ ]
    || hasSopsKeys
    || config.users.users.${user}.openssh.authorizedKeys.keys != [ ];
in
{
  options.core.sshRing = {
    enable = mkOption {
      type = types.bool;
      default = true;
      description = "Enable declarative SSH ring key management (OpenSSH itself remains enabled).";
    };

    disablePasswordAuth = mkOption {
      type = types.bool;
      default = false;
      description = "Disable OpenSSH password and keyboard-interactive authentication. Requires at least one authorized SSH key to prevent lockout.";
    };

    key = mkOption {
      type = types.nullOr (types.either types.str (types.listOf types.str));
      default = null;
      example = "ssh-ed25519 AAAA... user@host";
      description = "Literal public SSH key(s) declared by this host for other hosts to receive.";
    };

    sopsKey = mkOption {
      type = types.nullOr (types.either types.str (types.listOf types.str));
      default = null;
      example = "ssh-keyring/arthoplerau";
      description = "SOPS secret name(s) (in secrets.yaml) containing public SSH key(s) for receiving hosts to decrypt and authorize.";
    };

    receive = mkOption {
      type = types.listOf types.str;
      default = [ ];
      example = [
        "Arthoplerau"
        "Centuria"
      ];
      description = "Host names whose declared core.sshRing.key and core.sshRing.sopsKey values are authorized for this host's user.";
    };
  };

  config = mkMerge [
    {
      services.openssh = {
        enable = true;
        settings = {
          PasswordAuthentication = mkDefault true;
          PermitRootLogin = "no";
        };
      };
    }

    (mkIf cfg.enable {
    assertions = [
      {
        assertion = !cfg.disablePasswordAuth || hasAuthorizedKeys;
        message = "core.sshRing: host '${currentHost}' enables core.sshRing.disablePasswordAuth, but has no authorized SSH keys (via core.sshRing.receive or users.users.${user}.openssh.authorizedKeys.keys). Refusing to disable password authentication to prevent lockout.";
      }
      {
        assertion = unknownProviders == [ ];
        message =
          "core.sshRing: host '${currentHost}' references unknown host(s) in core.sshRing.receive: "
          + "${concatStringsSep ", " unknownProviders}. "
          + "Available hosts: ${concatStringsSep ", " (builtins.attrNames hosts)}.";
      }
      {
        assertion = !(elem currentHost cfg.receive);
        message = "core.sshRing: host '${currentHost}' must not include itself in core.sshRing.receive.";
      }
      {
        assertion = all (k: !(hasInfix "\n" k)) (normalizeKeys cfg.key);
        message = "core.sshRing: host '${currentHost}' core.sshRing.key must not contain embedded newlines (use a list of strings for multiple keys).";
      }
      {
        assertion = all (k: !(hasPrefix "/" k)) (normalizeKeys cfg.key);
        message = "core.sshRing: host '${currentHost}' core.sshRing.key must be a literal public key, not a filesystem path; use core.sshRing.sopsKey with the SOPS secret name instead.";
      }
      {
        assertion = all (k: !(hasInfix "\n" k) && !(hasPrefix "/" k)) (normalizeKeys cfg.sopsKey);
        message = "core.sshRing: host '${currentHost}' core.sshRing.sopsKey must be a SOPS secret name (e.g. \"ssh-keyring/arthoplerau\"), not a filesystem path or multiline string.";
      }
    ];

    warnings = map (
      name:
      "core.sshRing: host '${currentHost}' receives from '${name}', which has no SSH key declared in core.sshRing.key or core.sshRing.sopsKey (skipping)."
    ) emptyProviders;

    users.users.${user}.openssh.authorizedKeys.keys = receivedLiteralKeys;

    sops = mkIf hasSopsKeys {
      secrets = genAttrs receivedSopsKeys (_: { });

      templates.${sopsTemplateName} = {
        owner = user;
        mode = "0400";
        content =
          concatMapStringsSep "\n" (secName: config.sops.placeholder.${secName}) receivedSopsKeys + "\n";
      };
    };

      services.openssh = {
        authorizedKeysFiles = mkIf hasSopsKeys [
          "/run/secrets/rendered/ssh-ring-%u"
        ];
        settings = mkIf cfg.disablePasswordAuth {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
        };
      };
    })
  ];
}
