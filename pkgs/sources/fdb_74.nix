# Release assets of FoundationDB 7.4.6, per Nix system.
#
# Linux: the standalone binaries published on the GitHub release.
# macOS: the official installer (.pkg), unpacked by ../common/macos-pkg.nix.
{
  version = "7.4.6";

  # C headers for Linux (see ../common/fdb-headers.nix); the macOS installer
  # bundles its own.
  headers = {
    tarball = "sha256-tJKKOm5OT52p2xwk9Qv/bV1eUQJESH7nQsOhkl4050g=";
    types = "sha256-mEiiagSra/FXdMqIjPvz5gVOdsQTJyornRbTFtdANYk=";
  };

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "sha256-0aCXw5R/vEqt+/y0LarBAbQVAWBlY3f7oZvNvkZWUTw=";
      fdbserver = "sha256-LpvUzkYYIcXZeOERnUBl5/Lbjad2VSc6Ld0xF3VDqhg=";
      fdbcli = "sha256-sOR7m9A63cdFun7ig/p6DF/Xv+L6nZm/tjaSNp1WWcY=";
    };
    aarch64-linux = {
      arch = "aarch64";
      libfdb = "sha256-abpPSJnzml+ubb12XVhgVqLZ1BiWwPYORUnnan3j6gM=";
      fdbserver = "sha256-6/km/czPWguIR8rU797LTXZO/0lx102FmBk6k4X16aI=";
      fdbcli = "sha256-/NJT51juMlf0oqzxGCT6Sb9PuPVA83Arf7K7WTY2RJg=";
    };
  };

  darwin = {
    aarch64-darwin = {
      arch = "arm64";
      pkg = "sha256-ZyjANtLdvhurQR20xpZsfWZ3A25foE4IV2Sj9macqZ4=";
    };
  };
}
