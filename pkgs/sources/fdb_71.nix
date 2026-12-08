# Release assets of FoundationDB 7.1.67, per Nix system.
#
# Linux: the standalone binaries published on the GitHub release.
# macOS: not packaged for this series.
{
  version = "7.1.67";

  linux = {
    x86_64-linux = {
      arch = "x86_64";
      libfdb = "sha256-xSk83vv0YkSZFDIbtgaG6QoEcxi1RE+XFKvvjVitYg8=";
      fdbserver = "sha256-OG5UU9Z1dhh3qdwl/b9wS0sXB4B2Am8JI1v697eI5IY=";
      fdbcli = "sha256-8cnZptwvm47fEVPeCPKnLPQcsY15BqQj4EppARStkro=";
      fdbmonitor = "sha256-dRVtdYZRn9aXUJ2S6vUza4OedHfNPoA8k6xhsT/5wfw=";
      fdbbackup = "sha256-rd+0INZNEyPlGeYQALB09z4ZqaXFBLZ94j7LS9o3rfA=";
    };
  };

  darwin = { };
}
