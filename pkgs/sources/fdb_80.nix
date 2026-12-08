# Release assets of FoundationDB 8.0.1, per Nix system.
#
# Linux: the standalone binaries published on the GitHub release.
# macOS: the official installer (.pkg), unpacked by ../common/macos-pkg.nix.
{
  version = "8.0.1";

  # C headers for Linux (see ../common/fdb-headers.nix); the macOS installer
  # bundles its own.
  headers = {
    tarball = "a176e9dde97139f3ddcc14763e09b779a3e9fd21d375e360abcf45ff22c5734a";
    types = "0efd0e813d313df23a730ae10a668e64eb303c1454980c58da5ac9814fb2f11f";
  };

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "3934e236a33297c8d3a6b7cf3768c96c79df32c7303b459b48fd9183fe85f8fd";
      fdbserver = "5ca7388ad5c068bc7477c522fb8e29d22f29f3adc9292c60191d15d368103125";
      fdbcli = "50b9386005c17b1b16b84121af11e5c4c55e520be1e6c0681a294e59dd36ac64";
    };
    aarch64-linux = {
      arch = "aarch64";
      libfdb = "eba7b7fe425763a013532f7a04f896bcbef9e5a89ad992c8ac22b99f476146b2";
      fdbserver = "edf8c17588e4b820f594f6e8b2721b909ecb404b7c61dbbd3bf345666530abb8";
      fdbcli = "48266f48424c1e4e04ef38da50d78a66ee672010997b8eedf2017ece14e6b9c7";
    };
  };

  darwin = {
    aarch64-darwin = {
      arch = "arm64";
      pkg = "3db18e13f22d097b054ac5ccdf12025424b971bfe13e36ead8bb59a70e438ee3";
    };
  };
}
