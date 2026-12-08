# Unpacks the official FoundationDB macOS installer (.pkg) into
#   $out/clients/usr/local/{bin,lib,include,...}
#   $out/server/usr/local/libexec/{fdbserver,fdbmonitor}
#
# A .pkg is a xar archive whose sub-packages carry a gzipped cpio "Payload".
# The Mach-O files are copied untouched so their code signature stays valid.
#
# `release` is the resolved version and hash override (see ./release.nix).
{
  lib,
  stdenvNoCC,
  fetchurl,
  xar,
  cpio,
  sources,
  release,
}:

let
  src =
    sources.darwin.${stdenvNoCC.hostPlatform.system}
      or (throw "FoundationDB ${release.version}: no macOS installer for ${stdenvNoCC.hostPlatform.system}");
in
stdenvNoCC.mkDerivation {
  pname = "foundationdb-macos-pkg";
  inherit (release) version;

  src = fetchurl {
    url = "https://github.com/apple/foundationdb/releases/download/${release.version}/FoundationDB-${release.version}_${src.arch}.pkg";
    hash = release.hashOr src.pkg;
  };

  strictDeps = true;
  nativeBuildInputs = [
    xar
    cpio
  ];

  unpackPhase = ''
    runHook preUnpack
    mkdir pkg
    xar -xf $src -C pkg
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    for part in clients server; do
      mkdir -p $out/$part
      gzip -dc pkg/FoundationDB-$part.pkg/Payload | (cd $out/$part && cpio -idm --quiet)
    done
    runHook postInstall
  '';

  dontFixup = true;

  meta =
    import ./meta.nix {
      inherit lib sources;
      inherit (release) version;
    }
    // {
      description = "Unpacked FoundationDB macOS installer";
      platforms = builtins.attrNames sources.darwin;
    };
}
