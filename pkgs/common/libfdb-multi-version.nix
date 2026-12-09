# A directory of libfdb_c libraries for FoundationDB's multi-version client:
# https://apple.github.io/foundationdb/api-general.html#multi-version-client
#
# Layout (`.dylib` on macOS):
#   $out/lib/foundationdb/multiversion/libfdb_c_<version>.so   one per client
#
# An application links one libfdb (the primary client, usually the newest)
# and loads the others from this directory, through the
# `external_client_directory` network option or the
# FDB_NETWORK_OPTION_EXTERNAL_CLIENT_DIRECTORY environment variable. It can
# then talk to a cluster of any of these versions, which is what a rolling
# upgrade across series needs.
#
# By default the directory holds every series packaged for the system. To
# choose:
#   libfdbMultiVersion.override { clients = [ libfdb73 libfdb74 ]; }
#
# The files are real copies, on purpose. FoundationDB resolves symlinks when
# it scans the directory and then identifies each library by its file name:
# links to `<store path>/lib/libfdb_c.so` would all be named `libfdb_c.so`,
# and only the first one would be loaded, silently. For the same reason two
# clients of the same version cannot share a directory.
{
  lib,
  stdenv,
  runCommand,
  # Every libfdb of the overlay (see ../default.nix).
  allClients,
  # The libfdb packages to put in the directory. Null: the ones of
  # `allClients` that exist on this system.
  clients ? null,
}:

let
  selected =
    if clients != null then
      clients
    else
      lib.filter (lib.meta.availableOn stdenv.hostPlatform) allClients;
  versions = map (c: c.version) selected;
  extension = stdenv.hostPlatform.extensions.sharedLibrary;
  directory = "lib/foundationdb/multiversion";
in
assert lib.assertMsg (selected != [ ]) "libfdbMultiVersion: `clients` is empty";
assert lib.assertMsg (
  lib.unique versions == versions
) "libfdbMultiVersion: `clients` has several libraries of the same version (${toString versions})";
runCommand "libfdb_c-multiversion"
  {
    passthru = {
      clients = selected;
      # The path to give to the `external_client_directory` network option.
      inherit directory;
    };

    meta = {
      description = "FoundationDB C client libraries of several versions, for the multi-version client";
      homepage = "https://www.foundationdb.org";
      license = lib.licenses.asl20;
      # Prebuilt by upstream, not compiled from source.
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      # With the default `clients`: wherever the overlay has a libfdb.
      platforms = lib.unique (
        lib.concatMap (c: c.meta.platforms) (if clients != null then clients else allClients)
      );
    };
  }
  (
    ''
      mkdir -p $out/${directory}
    ''
    + lib.concatMapStrings (client: ''
      cp ${client}/lib/libfdb_c${extension} $out/${directory}/libfdb_c_${client.version}${extension}
    '') selected
  )
