# Release assets of FoundationDB 7.2.9, per Nix system.
#
# The 7.2 series ended upstream at 7.2.9. Only the client library is packaged
# (no fdbserver/fdbcli hash below, so no fdbserver72/fdbcli72 attribute).
{
  version = "7.2.9";

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "8ddfdc5073217740e5e733323e8858a1c3ad496f8db985bd88a769d02ee8642a";
    };
  };

  darwin = { };
}
