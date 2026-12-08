# libfdb_c for a given FoundationDB release (see ../sources).
#
# Layout, on every platform (libfdb_c.so on Linux, libfdb_c.dylib on macOS):
#   $out/lib/libfdb_c.{so,dylib}       the library, found by `buildInputs`
#   $out/include/foundationdb/         fdb_c.h and friends, plus fdb.options
#                                      (releases that publish headers: 7.3+)
#   $out/include/libfdb_c.{so,dylib}   -> ../lib, the historical location, so
#                                      `FDB_CLIENT_LIB_PATH=$out/include` keeps working
#   $out/nix-support/setup-hook        exports FDB_CLIENT_LIB_PATH=$out/lib
#
# On macOS the dylib's install name is rewritten from @rpath/libfdb_c.dylib to
# its absolute store path, so binaries linked against it run without any
# DYLD_LIBRARY_PATH (which SIP strips from child processes anyway).
#
# Another release of the series:
#   pkg.override { version = "..."; hash = "sha256-..."; }
# where `hash` is the SRI hash of the asset fetched on the current system
# (libfdb_c.<arch>.so on Linux, the installer on macOS; see ./release.nix).
# On Linux the headers are separate assets whose hashes are only known for
# the packaged version: an overridden version has no headers unless `headers`
# is given too, as `{ tarball = "sha256-..."; types = "sha256-..."; }` (see
# ./fdb-headers.nix).
{
  lib,
  stdenv,
  fetchurl,
  callPackage,
  autoPatchelfHook,
  xz,
  zlib,
  darwin,
  sources,
  version ? sources.version,
  hash ? null,
  headers ? null,
}:

let
  system = stdenv.hostPlatform.system;
  release = import ./release.nix {
    inherit
      sources
      version
      hash
      system
      ;
  };
  headerHashes =
    if headers != null then
      headers
    else if version == sources.version then
      sources.headers or null
    else
      null;
  # Evaluated lazily: only a Linux build on a system missing from the table throws.
  linux =
    sources.linux.${system} or (throw "FoundationDB ${version}: no Linux release asset for ${system}");

  # Consumers that put libfdb in their build inputs (foundationdb-sys reads
  # this variable) find the library without spelling out a store path.
  installSetupHook = ''
    mkdir -p $out/nix-support
    echo "export FDB_CLIENT_LIB_PATH=$out/lib" > $out/nix-support/setup-hook
  '';
in
stdenv.mkDerivation (
  finalAttrs:
  {
    pname = "libfdb_c";
    inherit version;

    strictDeps = true;
  }
  // (
    if stdenv.hostPlatform.isDarwin then
      {
        src = callPackage ./macos-pkg.nix { inherit sources release; };

        nativeBuildInputs = lib.optionals stdenv.hostPlatform.isAarch64 [
          darwin.autoSignDarwinBinariesHook
        ];

        dontUnpack = true;
        dontStrip = true;

        installPhase = ''
          runHook preInstall
          mkdir -p $out/lib $out/include
          cp $src/clients/usr/local/lib/libfdb_c.dylib $out/lib/libfdb_c.dylib
          chmod u+w $out/lib/libfdb_c.dylib
          install_name_tool -id $out/lib/libfdb_c.dylib $out/lib/libfdb_c.dylib
          chmod 555 $out/lib/libfdb_c.dylib
          ln -s ../lib/libfdb_c.dylib $out/include/libfdb_c.dylib
          cp -r $src/clients/usr/local/include/foundationdb $out/include/foundationdb
          ${installSetupHook}
          runHook postInstall
        '';
      }
    else
      {
        # `version` and `sha256` stay derivation attributes read through
        # `finalAttrs`, so the historical `overrideAttrs { version; sha256; }`
        # keeps working. Prefer `override { version; hash; }`, which also works
        # for fdbserver and fdbcli, and on macOS.
        sha256 = release.hashOr linux.libfdb;

        src = fetchurl {
          url = "https://github.com/apple/foundationdb/releases/download/${finalAttrs.version}/libfdb_c.${linux.arch}.so";
          sha256 = finalAttrs.sha256;
        };

        # Directory of C headers copied to $out/include/foundationdb, or null.
        # Null when no hashes are known for the version (see `headers` above).
        fdbHeaders =
          if headerHashes != null && finalAttrs.version == version then
            callPackage ./fdb-headers.nix {
              inherit version;
              headers = headerHashes;
            }
          else
            null;

        nativeBuildInputs = [ autoPatchelfHook ];
        # Runtime libraries autoPatchelf resolves DT_NEEDED entries against. What
        # the library needs varies by series (7.3: both, 8.0: zlib only, 7.1 and
        # 7.4: neither); only the ones it actually links end up in its RPATH and
        # closure.
        buildInputs = [
          xz
          zlib
        ];

        # The release asset is a bare shared object, not an archive.
        dontUnpack = true;

        installPhase = ''
          runHook preInstall
          mkdir -p $out/lib $out/include
          cp $src $out/lib/libfdb_c.so
          chmod 555 $out/lib/libfdb_c.so
          ln -s ../lib/libfdb_c.so $out/include/libfdb_c.so
          if [ -n "$fdbHeaders" ]; then
            mkdir $out/include/foundationdb
            cp $fdbHeaders/* $out/include/foundationdb/
          fi
          ${installSetupHook}
          runHook postInstall
        '';
      }
  )
  // {
    meta = import ./meta.nix { inherit lib sources version; } // {
      description = "FoundationDB C client library";
    };
  }
)
