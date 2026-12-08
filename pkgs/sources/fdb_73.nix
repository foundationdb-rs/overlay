# Release assets of FoundationDB 7.3.81, per Nix system.
#
# Linux: the standalone binaries published on the GitHub release.
# macOS: the official installer (.pkg), unpacked by ../common/macos-pkg.nix.
{
  version = "7.3.81";

  # C headers for Linux (see ../common/fdb-headers.nix); the macOS installer
  # bundles its own.
  headers = {
    tarball = "sha256-Te6seSS4sTAr+ZctutQ6RCS/i23lZj1LEpzf6QMaFVI=";
    types = "sha256-gupn5hWShzxjfiKHZPWSEXmnEIJr5VjuDRcDAjkT4U0=";
  };

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "sha256-IVn5vnAY3/xm1I6z1BBlcLE/a1mTqtatzn8Ef4BvvhM=";
      fdbserver = "sha256-y+aUi2LdmIA4quJRSSA5G+751FJN01v7g5uDdJscX+o=";
      fdbcli = "sha256-DXm/FbYJ1IhqovJTooIcoYwG7kek9lOwhkV3kZoL09A=";
      fdbmonitor = "sha256-4QQJVED1Fg7UGF2hWLSS+8xyqIwx5qaxMCTdLxPCgPI=";
      fdbbackup = "sha256-17ejW6n0FS/EEIfpzXzHCgdO4MOY0z8vg0x+vTWtgoQ=";
    };
    aarch64-linux = {
      arch = "aarch64";
      libfdb = "sha256-YhUneoTwm5Zo42sBGbn/v406isqIlvdnFnGuU9P7Vyw=";
      fdbserver = "sha256-b+NpfdejazPEMrURrVggxoaT7dde7XvRTM1PD/XHGNg=";
      fdbcli = "sha256-Lk0A7z8GHvMEgsQFzGugEk7nZyI7ON/klPH9kV7tYtg=";
      fdbmonitor = "sha256-gFWeHtZrzNs8YOLB5Fec3AtKGgLW6ZYifeIIqz+67QE=";
      fdbbackup = "sha256-0NszsXGLDHAc+7nv0M9MnhGX4g7UPe2ZIFsCs8c0idA=";
    };
  };

  darwin = {
    aarch64-darwin = {
      arch = "arm64";
      pkg = "sha256-z6gb6uasNkEPMRD4MrWC+CDOpPQ9fb8Mtgok2hgkxW8=";
    };
  };
}
