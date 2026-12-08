# fdbserver / fdbcli for a given FoundationDB release (see ../sources).
#
# Linux: the standalone release binary, patched with autoPatchelf.
# macOS: copied untouched from the official installer, so Apple's code
#        signature stays valid (no strip, no fixup).
#
# Another release of the series:
#   pkg.override { version = "..."; hash = "sha256-..."; }
# where `hash` is the SRI hash of the asset fetched on the current system
# (the bare binary on Linux, the installer on macOS; see ./release.nix).
{
  lib,
  stdenv,
  fetchurl,
  callPackage,
  autoPatchelfHook,
  xz,
  zlib,
  sources,
  binary,
  version ? sources.version,
  hash ? null,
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
  # Evaluated lazily: only a Linux build on a system missing from the table throws.
  linux =
    sources.linux.${system} or (throw "FoundationDB ${version}: no Linux release asset for ${system}");
  # Where the binary lives inside the unpacked macOS installer.
  darwinPath =
    {
      fdbserver = "server/usr/local/libexec/fdbserver";
      fdbcli = "clients/usr/local/bin/fdbcli";
    }
    .${binary};
in
stdenv.mkDerivation (
  {
    pname = binary;
    inherit version;

    strictDeps = true;
  }
  // (
    if stdenv.hostPlatform.isDarwin then
      {
        src = callPackage ./macos-pkg.nix { inherit sources release; };

        dontUnpack = true;
        dontFixup = true;

        installPhase = ''
          runHook preInstall
          mkdir -p $out/bin
          cp $src/${darwinPath} $out/bin/${binary}
          runHook postInstall
        '';
      }
    else
      {
        src = fetchurl {
          url = "https://github.com/apple/foundationdb/releases/download/${version}/${binary}.${linux.arch}";
          hash = release.hashOr linux.${binary};
        };

        nativeBuildInputs = [ autoPatchelfHook ];
        # Runtime libraries autoPatchelf resolves DT_NEEDED entries against. What a
        # binary needs varies by series (7.3: both, 8.0: zlib only, 7.1 and 7.4:
        # neither); only the ones it actually links end up in its RPATH and closure.
        buildInputs = [
          xz
          zlib
        ];

        # The release asset is a bare binary, not an archive.
        dontUnpack = true;

        installPhase = ''
          runHook preInstall
          install -Dm755 $src $out/bin/${binary}
          runHook postInstall
        '';
      }
  )
  // {
    meta = import ./meta.nix { inherit lib sources version; } // {
      description =
        {
          fdbserver = "FoundationDB server";
          fdbcli = "FoundationDB command line interface";
        }
        .${binary};
      mainProgram = binary;
    };
  }
)
