{ callPackage }:

callPackage ../common/fdb-binary.nix {
  sources = import ../sources/fdb_73.nix;
  binary = "fdbserver";
}
