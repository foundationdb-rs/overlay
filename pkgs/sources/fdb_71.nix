# Release assets of FoundationDB 7.1.61, per Nix system.
#
# Linux: the standalone binaries published on the GitHub release.
# macOS: not packaged for this series.
{
  version = "7.1.61";

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "sha256-882IT2pEYzBSIOshYPkQ4NvNUQnfyQrNQno3odCcqcw=";
      fdbserver = "sha256-b9MUAtXNCnlzBwd9bzlZGoBtOQaPxqKOPGy5a5YIFDg=";
      fdbcli = "sha256-gAdJU2fvLl3hv5PrlM+Ihv03VJTDfnWqMz6SWcKOv6Y=";
    };
  };

  darwin = { };
}
