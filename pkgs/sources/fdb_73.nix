# Release assets of FoundationDB 7.3.69, per Nix system.
#
# Linux: the standalone binaries published on the GitHub release.
# macOS: the official installer (.pkg), unpacked by ../common/macos-pkg.nix.
{
  version = "7.3.69";

  # C headers for Linux (see ../common/fdb-headers.nix); the macOS installer
  # bundles its own.
  headers = {
    tarball = "sha256-2rJLPQEr9Yqf8Tdokk2FqZikBJTZAEmnw3+80rwkH78=";
    types = "sha256-gupn5hWShzxjfiKHZPWSEXmnEIJr5VjuDRcDAjkT4U0=";
  };

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "sha256-fOtLHtSoZG+lej09vD8AkUNCRkiqUl8k8EmPhlD16Pw=";
      fdbserver = "sha256-SQ3Y3gULOIMQOudRPerN4zLHXppfBuGJc2DSH0OLHhc=";
      fdbcli = "sha256-xnkFFGC3xvYwIT9EPFI7iIFAPU2NnOOXqlhOEv7WWIg=";
    };
    aarch64-linux = {
      arch = "aarch64";
      libfdb = "sha256-FRKAwJIEhOxFVETlu2iMkhm6vmfwfTIOFVrbLrjlW44=";
      fdbserver = "sha256-CJDjq/Tjq7s5HWfeOCkAM9rwZBtCyh3inWLDuukS1PI=";
      fdbcli = "sha256-XjzhKi6hGYMjvmSVmwO/H9zKB2TnkmWq+ucD1jHLiNw=";
    };
  };

  darwin = {
    aarch64-darwin = {
      arch = "arm64";
      pkg = "sha256-a/vUisITVt4LqgwehMbjPRXZXQudAiw1p2JeXZKTtx4=";
    };
  };
}
