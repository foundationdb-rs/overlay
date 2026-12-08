# Release assets of FoundationDB 7.2.9, per Nix system.
#
# The 7.2 series ended upstream at 7.2.9. Only the client library is packaged
# (no fdbserver/fdbcli hash below, so no fdbserver72/fdbcli72 attribute).
{
  version = "7.2.9";

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "sha256-jd/cUHMhd0Dl5zMyPohYocOtSW+NuYW9iKdp0C7oZCo=";
    };
  };

  darwin = { };
}
