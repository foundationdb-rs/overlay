# Every program and the client library of a FoundationDB series in one
# package, laid out like the `foundationdb` package of nixpkgs:
#
#   $out/bin/                 fdbserver, fdbcli, fdbmonitor, fdbbackup,
#                             fdbrestore, fdbdr, backup_agent, dr_agent
#   $out/libexec/backup_agent
#   $lib/lib/libfdb_c.{so,dylib}
#   $dev/include/foundationdb/   (7.3 and later)
#
# so it can be given to the NixOS module:
#   services.foundationdb.package = pkgs.foundationdb74;
#
# It only links to the per-component packages (libfdbXY, fdbserverXY, ...),
# so it costs no extra download. Another release: override the components,
#   pkgs.foundationdb74.override { fdbserver = pkgs.fdbserver74.override { ... }; ... }
{
  lib,
  stdenvNoCC,
  sources,
  libfdb,
  fdbserver,
  fdbcli,
  fdbmonitor,
  fdbbackup,
}:

stdenvNoCC.mkDerivation {
  pname = "foundationdb";
  inherit (fdbserver) version;

  outputs = [
    "out"
    "lib"
    "dev"
  ];

  dontUnpack = true;
  # Only symlinks to packages that are already fixed up.
  dontPatchELF = true;
  dontStrip = true;
  dontPatchShebangs = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin $out/libexec $lib/lib $dev/include $dev/nix-support
    for pkg in ${fdbserver} ${fdbcli} ${fdbmonitor} ${fdbbackup}; do
      ln -s $pkg/bin/* $out/bin/
    done
    ln -s ${fdbbackup}/libexec/backup_agent $out/libexec/backup_agent
    ln -s ${libfdb}/lib/* $lib/lib/
    if [ -d ${libfdb}/include/foundationdb ]; then
      ln -s ${libfdb}/include/foundationdb $dev/include/foundationdb
    fi
    # Same hook as libfdb: foundationdb-sys reads this variable.
    echo "export FDB_CLIENT_LIB_PATH=$lib/lib" > $dev/nix-support/setup-hook
    runHook postInstall
  '';

  meta =
    import ./meta.nix {
      inherit lib sources;
      inherit (fdbserver) version;
    }
    // {
      description = "FoundationDB server, tools and client library";
      mainProgram = "fdbcli";
    };
}
