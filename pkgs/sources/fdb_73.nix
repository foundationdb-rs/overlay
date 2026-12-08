# Release assets of FoundationDB 7.3.69, per Nix system.
#
# Linux: the standalone binaries published on the GitHub release.
# macOS: the official installer (.pkg), unpacked by ../common/macos-pkg.nix.
{
  version = "7.3.69";

  # C headers for Linux (see ../common/fdb-headers.nix); the macOS installer
  # bundles its own.
  headers = {
    tarball = "dab24b3d012bf58a9ff13768924d85a998a40494d90049a7c37fbcd2bc241fbf";
    types = "82ea67e61592873c637e228764f5921179a710826be558ee0d1703023913e14d";
  };

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "7ceb4b1ed4a8646fa57a3d3dbc3f009143424648aa525f24f0498f8650f5e8fc";
      fdbserver = "490dd8de050b3883103ae7513deacde332c75e9a5f06e1897360d21f438b1e17";
      fdbcli = "c679051460b7c6f630213f443c523b8881403d4d8d9ce397aa584e12fed65888";
    };
    aarch64-linux = {
      arch = "aarch64";
      libfdb = "151280c0920484ec455444e5bb688c9219babe67f07d320e155adb2eb8e55b8e";
      fdbserver = "0890e3abf4e3abbb391d67de38290033daf0641b42ca1de29d62c3bae912d4f2";
      fdbcli = "5e3ce12a2ea1198323be64959b03bf1fdcca0764e79265aafae703d631cb88dc";
    };
  };

  darwin = {
    aarch64-darwin = {
      arch = "arm64";
      pkg = "6bfbd48ac21356de0baa0c1e84c6e33d15d95d0b9d022c35a7625e5d9293b71e";
    };
  };
}
