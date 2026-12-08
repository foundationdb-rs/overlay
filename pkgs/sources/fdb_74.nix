# Release assets of FoundationDB 7.4.6, per Nix system.
#
# Linux: the standalone binaries published on the GitHub release.
# macOS: the official installer (.pkg), unpacked by ../common/macos-pkg.nix.
{
  version = "7.4.6";

  # C headers for Linux (see ../common/fdb-headers.nix); the macOS installer
  # bundles its own.
  headers = {
    tarball = "b4928a3a6e4e4f9da9db1c24f50bff6d5d5e510244487ee742c3a1925e34e748";
    types = "9848a26a04ab6bf15774ca888cfbf3e6054e76c413272a2b9d16d316d7403589";
  };

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "d1a097c3947fbc4aadfbfcb42daac101b4150160656377fba19bcdbe4656513c";
      fdbserver = "2e9bd4ce461821c5d978e1119d4065e7f2db8da77655273a2ddd31177543aa18";
      fdbcli = "b0e47b9bd03addc745ba7ee283fa7a0c5fd7bfe2fa9d99bfb63692369d5659c6";
    };
    aarch64-linux = {
      arch = "aarch64";
      libfdb = "69ba4f4899f39a5fae6dbd765d586056a2d9d41896c0f60e4549e76a7de3ea03";
      fdbserver = "ebf926fdcccf5a0b8847cad4efdecb4d764eff4971d74d8598193a9385f5e9a2";
      fdbcli = "fcd253e758ee3257f4a2acf11824fa49bf4fb8f540f3702b7fb2bb5936364498";
    };
  };

  darwin = {
    aarch64-darwin = {
      arch = "arm64";
      pkg = "6728c036d2ddbe1bab411db4c6966c7d6677036e5fa04e085764a3f6669ca99e";
    };
  };
}
