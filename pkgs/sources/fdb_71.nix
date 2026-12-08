# Release assets of FoundationDB 7.1.61, per Nix system.
#
# Linux: the standalone binaries published on the GitHub release.
# macOS: not packaged for this series.
{
  version = "7.1.61";

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "f3cd884f6a4463305220eb2160f910e0dbcd5109dfc90acd427a37a1d09ca9cc";
      fdbserver = "6fd31402d5cd0a797307077d6f39591a806d39068fc6a28e3c6cb96b96081438";
      fdbcli = "8007495367ef2e5de1bf93eb94cf8886fd375494c37e75aa333e9259c28ebfa6";
    };
  };

  darwin = { };
}
