# Release assets of FoundationDB 7.4.11, per Nix system.
#
# Linux: the standalone binaries published on the GitHub release.
# macOS: the official installer (.pkg), unpacked by ../common/macos-pkg.nix.
{
  version = "7.4.11";

  # C headers for Linux (see ../common/fdb-headers.nix); the macOS installer
  # bundles its own.
  headers = {
    tarball = "sha256-nOZ/7o+FvLDuxtmTPlszialSqxXunrVTA0NYNr7PVto=";
    types = "sha256-mEiiagSra/FXdMqIjPvz5gVOdsQTJyornRbTFtdANYk=";
  };

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "sha256-nHmD4l77mnBW9VMeuSiWngHdt/j0/bLJK9SBsYGK2YY=";
      fdbserver = "sha256-muAQZpqbVUbgKtqgNtBKu4u9FfV69CgqIIGk3h3/XaM=";
      fdbcli = "sha256-a6r01bMlcuM7Nm4t0rAUZlMEuEN35Tm+stX3BbHY83Q=";
      fdbmonitor = "sha256-JSPIYykK/OX2w8ecblQJqqycBG+H/Fe3365vFLy2dv4=";
      fdbbackup = "sha256-cUye7vJ1MLkx8mm057bfRbXuzJ0iCvsrH+fFhf4O5+w=";
    };
    aarch64-linux = {
      arch = "aarch64";
      libfdb = "sha256-8HBvTrfs9cwxVakoQdsfmTZoFVM+XalDqqMJ3oP6ANQ=";
      fdbserver = "sha256-H2f0F9RATk67fmRODevWxeIXZG2Ey2feXQwZe9hib9w=";
      fdbcli = "sha256-yty1v/egywFo7JNd+GweE7sALfBedNFJhoFQdTlWbGI=";
      fdbmonitor = "sha256-5KV23ypvwxqDRiNrTYrGzdWq3o6CRlkWY4iI+nkHwxc=";
      fdbbackup = "sha256-EIfo8y7deiH4nwb1/fS9YkG0I3W5YzrficF+gVZd4vA=";
    };
  };

  darwin = {
    aarch64-darwin = {
      arch = "arm64";
      pkg = "sha256-c5q1wUgEsOHpA6vET4ivOqkTx5Fw+88xOleJzLcsuFk=";
    };
  };
}
