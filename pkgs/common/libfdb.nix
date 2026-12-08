# libfdb_c for a given FoundationDB release (see ../sources).
#
# Layout:
#   Linux: $out/include/libfdb_c.so (historical layout, kept for compatibility)
#   macOS: $out/lib/libfdb_c.dylib, plus $out/include/libfdb_c.dylib -> ../lib,
#          so `FDB_CLIENT_LIB_PATH=$out/include` works on every platform.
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
in
stdenv.mkDerivation (finalAttrs: {
  pname = "libfdb_c";
  inherit (sources) version;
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
    runHook postInstall
  '';
} else {
  # Kept as an attribute so `overrideAttrs { version; sha256; }` keeps working.
  sha256 = linux.libfdb;

  src = fetchurl {
    url = "https://github.com/apple/foundationdb/releases/download/${finalAttrs.version}/libfdb_c.${linux.arch}.so";
    sha256 = "${finalAttrs.sha256}";
  };

  nativeBuildInputs = [ autoPatchelfHook xz zlib ];

  unpackPhase = ":";

  installPhase = ''
    mkdir -p $out/include
    cp $src $out/include/libfdb_c.so
    chmod 555 $out/include/libfdb_c.so
  '';
})
// {
  meta = {
    description = "FoundationDB C client library ${sources.version}";
    homepage = "https://github.com/apple/foundationdb";
    license = lib.licenses.asl20;
    platforms = builtins.attrNames sources.linux ++ builtins.attrNames sources.darwin;
  };
})
