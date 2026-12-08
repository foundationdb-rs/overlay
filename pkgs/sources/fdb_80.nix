# Release assets of FoundationDB 8.0.1, per Nix system.
#
# Linux: the standalone binaries published on the GitHub release.
# macOS: the official installer (.pkg), unpacked by ../common/macos-pkg.nix.
{
  version = "8.0.1";

  # C headers for Linux (see ../common/fdb-headers.nix); the macOS installer
  # bundles its own.
  headers = {
    tarball = "sha256-oXbp3elxOfPdzBR2Pgm3eaPp/SHTdeNgq89F/yLFc0o=";
    types = "sha256-Dv0OgT0xPfI6cwrhCmaOZOswPBRUmAxY2lrJgU+y8R8=";
  };

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "sha256-OTTiNqMyl8jTprfPN2jJbHnfMscwO0WbSP2Rg/6F+P0=";
      fdbserver = "sha256-XKc4itXAaLx0d8Ui+44p0i8p863JKSxgGR0V02gQMSU=";
      fdbcli = "sha256-ULk4YAXBexsWuEEhrxHlxMVeUgvh5sBoGilOWd02rGQ=";
      fdbmonitor = "sha256-b41X7AMy/qC5s3MDRv/tnHGTgJjzSsVlnUa7M/KrfCI=";
      fdbbackup = "sha256-tcw13RPfXXSNaIgTicGRx9AMNhI+t9r/gaAmGmkz14w=";
    };
    aarch64-linux = {
      arch = "aarch64";
      libfdb = "sha256-66e3/kJXY6ATUy96BPiWvL755aia2ZLIrCK5n0dhRrI=";
      fdbserver = "sha256-7fjBdYjkuCD1lPbosnIbkJ7LQEt8Ydu9O/NFZmUwq7g=";
      fdbcli = "sha256-SCZvSEJMHk4E7zjaUNeKZu5nIBCZe47t8gF+zhTmucc=";
      fdbmonitor = "sha256-8mqEKOeMmJXS9yub0Nh+J7Cczn0TiRxtd1ZvNGkkn34=";
      fdbbackup = "sha256-8L/tQMEJ85LiPEZtFyU9S4Y+YlMZ5tjyGK5xDDaVMoI=";
    };
  };

  darwin = {
    aarch64-darwin = {
      arch = "arm64";
      pkg = "sha256-PbGOE/ItCXsFSsXM3xICVCS5cb/hPjbq2LtZpw5DjuM=";
    };
  };
}
