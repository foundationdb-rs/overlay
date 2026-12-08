{ callPackage }:

callPackage ../common/fdb-binary.nix {
  sources = import ../sources/fdb_74.nix;
  binary = "fdbserver";
}
