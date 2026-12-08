# The C headers of a FoundationDB release, as a flat directory:
#   fdb_c.h  fdb_c_apiversion.g.h  fdb_c_options.g.h  fdb_c_types.h  fdb.options
#
# Upstream publishes them as the `fdb-headers-<version>.tar.gz` release asset,
# but that archive omits fdb_c_types.h, which fdb_c.h includes. It is a plain
# (not generated) file, so it is taken from the source tree at the release tag.
{ lib, stdenvNoCC, fetchurl, sources }:

stdenvNoCC.mkDerivation {
  pname = "fdb-headers";
  inherit (sources) version;

  src = fetchurl {
    url = "https://github.com/apple/foundationdb/releases/download/${sources.version}/fdb-headers-${sources.version}.tar.gz";
    sha256 = sources.headers.tarball;
  };

  typesHeader = fetchurl {
    url = "https://raw.githubusercontent.com/apple/foundationdb/${sources.version}/bindings/c/foundationdb/fdb_c_types.h";
    sha256 = sources.headers.types;
  };

  # The archive has no top-level directory.
  sourceRoot = ".";

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp fdb_c.h fdb_c_apiversion.g.h fdb_c_options.g.h fdb.options $out/
    cp $typesHeader $out/fdb_c_types.h
    chmod 444 $out/*
    runHook postInstall
  '';

  dontFixup = true;

  meta = {
    description = "FoundationDB C headers";
    homepage = "https://www.foundationdb.org";
    license = lib.licenses.asl20;
    platforms = lib.platforms.all;
  };
}
