{ callPackage }:

callPackage ../common/libfdb.nix { sources = import ../sources/fdb_74.nix; }
