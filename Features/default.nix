{ lib, ... }:
let
  inherit (lib) filterAttrs hasSuffix mapAttrsToList concatLists;
  categories = builtins.attrNames (
    filterAttrs (_: type: type == "directory") (builtins.readDir ./.)
  );
  discoverCategory =
    cat:
    mapAttrsToList (name: _: ./${cat}/${name}) (
      filterAttrs (
        name: type: type == "directory" || (type == "regular" && hasSuffix ".nix" name)
      ) (builtins.readDir ./${cat})
    );
in
{
  imports = concatLists (map discoverCategory categories);
}
