# The overlay's attribute set, generated from ./sources.
#
# Every ./sources/fdb_XY.nix file is one FoundationDB series and yields:
#   libfdbXY     always
#   fdbserverXY  when the series ships fdbserver
#   fdbcliXY     when the series ships fdbcli
#
# Adding a series (or bumping one) only means touching a file in ./sources.
#
# `lib` must come from the previous package set (`prev.lib`): the attribute
# names of an overlay cannot depend on its own result.
{ lib, callPackage }:

let
  # "fdb_74.nix" -> "74"; anything else in ./sources is ignored.
  seriesOf =
    file:
    let
      m = builtins.match "fdb_([0-9]+)\\.nix" file;
    in
    if m == null then null else builtins.head m;

  series = lib.filter (s: s != null) (map seriesOf (builtins.attrNames (builtins.readDir ./sources)));

  # A series ships a binary when a Linux system has a hash for it, or when it
  # has a macOS installer (which always bundles fdbserver and fdbcli).
  ships =
    sources: binary:
    sources.darwin != { } || lib.any (s: s ? ${binary}) (builtins.attrValues sources.linux);

  packagesFor =
    s:
    let
      sources = import (./sources + "/fdb_${s}.nix");
      binary =
        name:
        lib.optionalAttrs (ships sources name) {
          "${name}${s}" = callPackage ./common/fdb-binary.nix {
            inherit sources;
            binary = name;
          };
        };
    in
    {
      "libfdb${s}" = callPackage ./common/libfdb.nix { inherit sources; };
    }
    // binary "fdbserver"
    // binary "fdbcli";
in
lib.foldl' (acc: s: acc // packagesFor s) { } series
