{
  description = "A shell with a FoundationDB release that the overlay does not package";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    fdb-overlay.url = "github:foundationdb-rs/overlay";
    # Build the overlay with the nixpkgs of this flake instead of the one it pins.
    fdb-overlay.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      nixpkgs,
      fdb-overlay,
      ...
    }:
    let
      system = "x86_64-linux";

      pkgs = import nixpkgs {
        inherit system;
        overlays = [ fdb-overlay.overlays.default ];
      };

      # Another release of a packaged series: override `version` and `hash`.
      # `hash` is the SRI hash of the release asset for the current system,
      # here the x86_64 Linux ones. Upstream publishes them next to each asset
      # (`<asset>.sha256`, in hex):
      #   nix hash convert --hash-algo sha256 --to sri <hex>
      # or let Nix download and hash the asset:
      #   nix store prefetch-file https://github.com/apple/foundationdb/releases/download/7.1.49/fdbserver.x86_64
      libfdb7149 = pkgs.libfdb71.override {
        version = "7.1.49";
        hash = "sha256-dGQyYoH409a60uT+hfSU6EzVSoQvvtI3wfy+PxOH+dE=";
      };
      fdbserver7149 = pkgs.fdbserver71.override {
        version = "7.1.49";
        hash = "sha256-IeD0pZlwciOsR4FBdeV2WmCOq3KDY36VmLgYHjyEQmE=";
      };
      fdbcli7149 = pkgs.fdbcli71.override {
        version = "7.1.49";
        hash = "sha256-ns0wYD6jJ+FzXXnCseVHTLcfkY1ZqvtODUnQ9VzFvMI=";
      };
    in
    {
      devShells."${system}".default = pkgs.mkShell {
        # libfdb sets FDB_CLIENT_LIB_PATH through its setup hook.
        packages = [
          libfdb7149
          fdbserver7149
          fdbcli7149
        ];

        # Where the dynamic loader finds libfdb_c when a built binary runs,
        # for linkers that do not go through the wrapper of nixpkgs.
        LD_LIBRARY_PATH = "${libfdb7149}/lib";
      };
    };
}
