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
{ lib, stdenv, fetchurl, callPackage, autoPatchelfHook, xz, zlib, darwin, sources }:

let
  system = stdenv.hostPlatform.system;
  # Evaluated lazily: only a Linux build on a system missing from the table throws.
  linux = sources.linux.${system}
    or (throw "FoundationDB ${sources.version}: no Linux release asset for ${system}");

  # Consumers that put libfdb in their build inputs (foundationdb-sys reads
  # this variable) find the library without spelling out a store path.
  installSetupHook = ''
    mkdir -p $out/nix-support
    echo "export FDB_CLIENT_LIB_PATH=$out/lib" > $out/nix-support/setup-hook
  '';
in
stdenv.mkDerivation (finalAttrs: {
  pname = "libfdb_c";
  inherit (sources) version;

  strictDeps = true;
}
// (if stdenv.hostPlatform.isDarwin then {
  src = callPackage ./macos-pkg.nix { inherit sources; };

  nativeBuildInputs = lib.optionals stdenv.hostPlatform.isAarch64 [ darwin.autoSignDarwinBinariesHook ];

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
} else {
  # Kept as an attribute so `overrideAttrs { version; sha256; }` keeps working.
  sha256 = linux.libfdb;

  src = fetchurl {
    url = "https://github.com/apple/foundationdb/releases/download/${finalAttrs.version}/libfdb_c.${linux.arch}.so";
    sha256 = "${finalAttrs.sha256}";
  };

  # Directory of C headers copied to $out/include/foundationdb, or null.
  # Only the packaged version has known hashes: overriding `version` drops the
  # headers unless `fdbHeaders` is overridden too.
  fdbHeaders =
    if sources ? headers && finalAttrs.version == sources.version
    then callPackage ./fdb-headers.nix { inherit sources; }
    else null;

  nativeBuildInputs = [ autoPatchelfHook ];
  # Runtime libraries autoPatchelf resolves DT_NEEDED entries against. What
  # the library needs varies by series (7.3: both, 8.0: zlib only, 7.1 and
  # 7.4: neither); only the ones it actually links end up in its RPATH and
  # closure.
  buildInputs = [ xz zlib ];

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
})
// {
  meta = import ./meta.nix { inherit lib sources; } // {
    description = "FoundationDB C client library";
  };
})
