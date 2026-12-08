# fdbserver / fdbcli for a given FoundationDB release (see ../sources).
#
# Linux: the standalone release binary, patched with autoPatchelf.
# macOS: copied untouched from the official installer, so Apple's code
#        signature stays valid (no strip, no fixup).
{ lib, stdenv, fetchurl, callPackage, autoPatchelfHook, xz, zlib, sources, binary }:

let
  system = stdenv.hostPlatform.system;
  # Evaluated lazily: only a Linux build on a system missing from the table throws.
  linux = sources.linux.${system}
    or (throw "FoundationDB ${sources.version}: no Linux release asset for ${system}");
  # Where the binary lives inside the unpacked macOS installer.
  darwinPath = {
    fdbserver = "server/usr/local/libexec/fdbserver";
    fdbcli = "clients/usr/local/bin/fdbcli";
  }.${binary};
in
stdenv.mkDerivation (finalAttrs: {
  pname = binary;
  inherit (sources) version;
}
// (if stdenv.hostPlatform.isDarwin then {
  src = callPackage ./macos-pkg.nix { inherit sources; };

  dontUnpack = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    cp $src/${darwinPath} $out/bin/${binary}
    runHook postInstall
  '';
} else {
  src = fetchurl {
    url = "https://github.com/apple/foundationdb/releases/download/${finalAttrs.version}/${binary}.${linux.arch}";
    sha256 = linux.${binary};
  };

  nativeBuildInputs = [ autoPatchelfHook xz zlib ];

  # The release asset is a bare binary, not an archive.
  unpackPhase = ":";

  installPhase = ''
    mkdir -p $out/bin
    cp $src $out/bin/${binary}
    chmod +x $out/bin/${binary}
  '';
})
// {
  meta = {
    description = "FoundationDB ${binary} ${sources.version}";
    homepage = "https://github.com/apple/foundationdb";
    license = lib.licenses.asl20;
    platforms = builtins.attrNames sources.linux ++ builtins.attrNames sources.darwin;
    mainProgram = binary;
  };
})
