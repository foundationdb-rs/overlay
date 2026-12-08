# fdbserver / fdbcli / fdbmonitor / fdbbackup for a given FoundationDB release
# (see ../sources).
#
# Linux: the standalone release binary, patched with autoPatchelf.
# macOS: copied untouched from the official installer, so Apple's code
#        signature stays valid (no strip, no fixup).
#
# Another release of the series:
#   pkg.override { version = "..."; hash = "sha256-..."; }
# where `hash` is the SRI hash of the asset fetched on the current system
# (the bare binary on Linux, the installer on macOS; see ./release.nix).
#
# fdbbackup is one program that picks its role from the name it is called
# with. Like upstream's installers, the package ships the other roles as
# symlinks: bin/{fdbrestore,fdbdr,dr_agent,backup_agent}, and
# libexec/backup_agent, where the NixOS module of nixpkgs expects the agent.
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
      fdbmonitor = "server/usr/local/libexec/fdbmonitor";
      # bin/fdbbackup is a symlink to this file in the installer.
      fdbbackup = "clients/usr/local/foundationdb/backup_agent/backup_agent";
    }
    .${binary};
  # The other names of the fdbbackup binary.
  installRoles = lib.optionalString (binary == "fdbbackup") ''
    for role in fdbrestore fdbdr dr_agent backup_agent; do
      ln -s fdbbackup $out/bin/$role
    done
    mkdir -p $out/libexec
    ln -s ../bin/fdbbackup $out/libexec/backup_agent
  '';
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
          ${installRoles}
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
          ${installRoles}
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
          fdbmonitor = "FoundationDB process supervisor";
          fdbbackup = "FoundationDB backup, restore and DR tools";
        }
        .${binary};
      mainProgram = binary;
    };
  }
)
