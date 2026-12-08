# Resolves the release a package is built from: the one of its series table
# (../sources), unless `version` and `hash` are overridden:
#
#   pkgs.fdbserver74.override { version = "7.4.5"; hash = "sha256-..."; }
#
# `hash` is the SRI hash of the release asset the package fetches on the
# current system: the standalone library or binary on Linux, the installer
# (.pkg) on macOS. A table hash only matches the table's version, so
# overriding `version` alone is an evaluation error rather than a hash
# mismatch at build time.
{
  sources,
  version,
  hash,
  system,
}:

{
  inherit version;

  # The hash of an asset, given the one the table has for `sources.version`.
  hashOr =
    tableHash:
    if hash != null then
      hash
    else if version == sources.version then
      tableHash
    else
      throw ''
        FoundationDB ${version}: overriding `version` also needs `hash`, the SRI hash of the release asset for ${system}, e.g.
          pkg.override { version = "${version}"; hash = "sha256-..."; }
      '';
}
