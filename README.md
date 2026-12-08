# FoundationDB Nix Overlay [![CI](https://github.com/foundationdb-rs/overlay/actions/workflows/ci.yml/badge.svg)](https://github.com/foundationdb-rs/overlay/actions/workflows/ci.yml)

A Nix overlay to easily use FoundationDB binaries in your Nix projects.

## Packages Provided

This overlay provides the following packages:

*   `libfdb`: The FoundationDB C client library.
    *   Versions: 7.1, 7.2, 7.3, 7.4, 8.0
*   `fdbserver`: The FoundationDB server.
    *   Versions: 7.1, 7.3, 7.4, 8.0
*   `fdbcli`: The FoundationDB command-line interface.
    *   Versions: 7.1, 7.3, 7.4, 8.0

The same packages are flake outputs, named `libfdbXY`, `fdbserverXY` and `fdbcliXY` (`nix flake
show github:foundationdb-rs/overlay` lists the ones your system has), so they can be built or
run without writing a flake:

```bash
nix build github:foundationdb-rs/overlay#libfdb74
nix run github:foundationdb-rs/overlay#fdbcli74 -- --version
nix develop github:foundationdb-rs/overlay   # shell with libfdb74, fdbserver74 and fdbcli74
```

## Supported platforms

| Versions      | x86_64-linux | aarch64-linux | aarch64-darwin (Apple Silicon) |
|---------------|:------------:|:-------------:|:------------------------------:|
| 7.1, 7.2      | yes          |               |                                |
| 7.3, 7.4, 8.0 | yes          | yes           | yes                            |

Building a package on a platform it does not support fails at evaluation with an explicit
error.

On Linux, packages wrap the standalone binaries from the GitHub release. On macOS they are
extracted from Apple's official installer (`FoundationDB-<version>_arm64.pkg`), so `fdbserver`
runs natively, no container needed. `fdbserver` and `fdbcli` are copied untouched (Apple's code
signature stays valid). `libfdb_c.dylib` gets its install name rewritten to its store path, so
binaries linked against it run without `DYLD_LIBRARY_PATH`.

### `libfdb` layout

| Path | Content |
|------|---------|
| `$out/lib/libfdb_c.so` (`.dylib` on macOS) | the C client library |
| `$out/include/foundationdb/` | `fdb_c.h`, `fdb_c_apiversion.g.h`, `fdb_c_options.g.h`, `fdb_c_types.h` and `fdb.options` (7.3 and later; upstream publishes no headers for 7.1 and 7.2) |
| `$out/include/libfdb_c.so` (`.dylib` on macOS) | symlink to the library, its location before the `$out/lib` layout |

Putting a `libfdb` package in `buildInputs` (or in `packages` of a `mkShell`) is enough to
compile and link against it: the compiler finds `<foundationdb/fdb_c.h>` and `-lfdb_c`, and a
setup hook exports `FDB_CLIENT_LIB_PATH=$out/lib`, which
[foundationdb-rs](https://github.com/foundationdb-rs/foundationdb-rs) reads. With several
`libfdb` versions in the same environment, the last one sets the variable.

Existing setups that point at `${libfdb74}/include` keep working through the symlink.

## Using another release of a series

Every package takes `version` and `hash` arguments, so a release that is not the packaged one
is an `override` away (see the [override example](./examples/override/flake.nix)):

```nix
fdbserver7149 = pkgs.fdbserver71.override {
  version = "7.1.49";
  hash = "sha256-IeD0pZlwciOsR4FBdeV2WmCOq3KDY36VmLgYHjyEQmE=";
};
```

`hash` is the SRI hash of the release asset fetched on your system, so it differs per package
and per platform:

| Platform | Asset |
|----------|-------|
| Linux | `libfdb_c.<arch>.so`, `fdbserver.<arch>`, `fdbcli.<arch>` (`<arch>` is `x86_64` or `aarch64`) |
| macOS | `FoundationDB-<version>_arm64.pkg`, the same hash for the three packages |

Upstream publishes a `<asset>.sha256` file (hex) next to each Linux asset;
`nix hash convert --hash-algo sha256 --to sri <hex>` turns it into an SRI hash, and
`nix store prefetch-file <url>` computes it for any asset. Overriding `version` without `hash`
fails at evaluation.

On Linux the C headers are separate assets, so an overridden `libfdb` has no
`$out/include/foundationdb/` unless their hashes are given too (on macOS they come with the
installer):

```nix
pkgs.libfdb74.override {
  version = "7.4.5";
  hash = "sha256-...";    # libfdb_c.x86_64.so
  headers = {
    tarball = "sha256-..."; # fdb-headers-7.4.5.tar.gz
    types = "sha256-...";   # bindings/c/foundationdb/fdb_c_types.h at tag 7.4.5
  };
}
```

The older `libfdb71.overrideAttrs { version = ...; sha256 = ...; }` form still works for
`libfdb` on Linux, but nixpkgs warns about it; prefer `override`.

## How to Use

Add the overlay to the inputs of your `flake.nix`, and make it follow your `nixpkgs` so that
only one nixpkgs is downloaded and evaluated:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    fdb-overlay.url = "github:foundationdb-rs/overlay";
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
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [
          libfdb74
          fdbserver74
          fdbcli74
        ];
      };
    };
}
```

This creates a development shell with the client library, the server and the CLI of 7.4.

### Examples

Two complete flakes live in [`examples`](./examples/), both built by CI:

- [`examples/rust`](./examples/rust/flake.nix): a Rust development shell for
  [foundationdb-rs](https://github.com/foundationdb-rs/foundationdb-rs) on the three supported
  systems, with the toolchain, bindgen's environment, `libfdb74`, `fdbserver74` and `fdbcli74`.
- [`examples/override`](./examples/override/flake.nix): a shell with a release the overlay does
  not package (7.1.49), see [Using another release of a series](#using-another-release-of-a-series).

Try one without copying it:

```bash
nix develop "github:foundationdb-rs/overlay?dir=examples/rust"
```

From a clone, `nix develop ./examples/rust --override-input fdb-overlay .` uses the overlay of
the checkout instead of the published one.

## Adding or bumping a version

Each series is one table in [`pkgs/sources`](./pkgs/sources) (`fdb_74.nix` for 7.4): the
version, plus the hashes of its release assets per system. The overlay attributes
(`libfdb74`, `fdbserver74`, `fdbcli74`) are generated from these files by
[`pkgs/default.nix`](./pkgs/default.nix), so a bump or a new series only touches `pkgs/sources`.

## Testing

To check that the overlay is working correctly, you can run the following command:

```bash
nix flake check .
```

The checks are generated for every series packaged for the current system:

- `check-simple-XY` checks the layout of `libfdbXY`, then links a program against the library
  and runs it.
- `check-link-XY` compiles against the shipped C headers (7.3 and later).
- `check-cluster-XY` starts a single-process cluster with `fdbserverXY`, writes a key with
  `fdbcliXY`, and reads it back from a C client linked against `libfdbXY`
  ([`tests/client.c`](./tests/client.c)). It runs in the build sandbox, so it also runs on macOS.
- `check-example-rust` builds the shell of the Rust example, links a Rust program against
  `libfdb_c` in it and runs it; `check-example-override` (x86_64-linux only) builds the shell of
  the override example.
- `check-format` checks that every Nix file is formatted; `nix fmt` formats them.
- `cluster-vm-test-XY` (x86_64-linux only, needs KVM) boots two NixOS VMs forming one cluster.

A client only talks to a server of its own series; reaching another series needs the
multi-version client, which the overlay does not package yet.