{ callPackage }:

callPackage ../common/libfdb.nix { sources = import ../sources/fdb_73.nix; }
