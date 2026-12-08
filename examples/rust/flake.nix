{
  description = "A Rust development shell for foundationdb-rs, with FoundationDB 7.4";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    fdb-overlay.url = "github:foundationdb-rs/overlay";
    # Build the overlay with the nixpkgs of this flake instead of the one it
    # pins: one nixpkgs to download and evaluate, and one glibc for the shell.
    fdb-overlay.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      nixpkgs,
      fdb-overlay,
      ...
    }:
    let
      # The systems 7.4 is packaged for.
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      devShells = forAllSystems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            overlays = [ fdb-overlay.overlays.default ];
          };
        in
        {
          default = pkgs.mkShell {
            packages = with pkgs; [
              # Rust toolchain of nixpkgs. To follow a rust-toolchain.toml,
              # add https://github.com/oxalica/rust-overlay to the overlays
              # and use `rust-bin.fromRustupToolchainFile` instead.
              cargo
              rustc
              clippy
              rustfmt

              # foundationdb-sys generates its bindings with bindgen: this
              # hook sets LIBCLANG_PATH and BINDGEN_EXTRA_CLANG_ARGS.
              rustPlatform.bindgenHook

              # The client library. Its setup hook exports
              # FDB_CLIENT_LIB_PATH, which foundationdb-sys reads to find
              # libfdb_c at link time. Enable the `embedded-fdb-include`
              # feature of the `foundationdb` crate next to `fdb-7_4`:
              # without it the crate reads the headers from /usr/include.
              libfdb74

              # A server and its CLI, to run the tests against a local cluster:
              #   fdbserver -p 127.0.0.1:4500 -C fdb.cluster -d data -L logs &
              #   fdbcli -C fdb.cluster --exec 'configure new single memory'
              # with `test:test@127.0.0.1:4500` in fdb.cluster.
              fdbserver74
              fdbcli74
            ];

            # Where the dynamic loader finds libfdb_c when a built binary or
            # test runs. The linker wrapper of nixpkgs already records the
            # path in the binary, but a linker that bypasses it does not
            # (rust-lld, the default of rustup toolchains on x86_64 Linux).
            # Not needed on macOS, where the library is referenced by its
            # store path.
            LD_LIBRARY_PATH = "${pkgs.libfdb74}/lib";
          };
        }
      );
    };
}
