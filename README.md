# FoundationDB Nix Overlay [![CI](https://github.com/foundationdb-rs/overlay/actions/workflows/ci.yml/badge.svg)](https://github.com/foundationdb-rs/overlay/actions/workflows/ci.yml)

A Nix overlay and flake packaging the official FoundationDB binaries (client library, server,
CLI, `fdbmonitor` and the backup tools, 7.1 to 8.0) for x86_64-linux, aarch64-linux and
aarch64-darwin.

## Quick start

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

`nix develop` then opens a shell with the client library, the server and the CLI of 7.4.
Attribute names always carry the series (`libfdb74`, not `libfdb`): see
[Packages](#packages) for the full list, and [Supported platforms](#supported-platforms) for
the values `system` can take. To stay clear of breaking changes, follow a major
instead of `main` with `github:foundationdb-rs/overlay/v1`, see
[Releases and support policy](#releases-and-support-policy).

To try the packages without writing a flake:

```bash
nix develop github:foundationdb-rs/overlay   # shell with libfdb74, fdbserver74 and fdbcli74
nix run github:foundationdb-rs/overlay#fdbcli74 -- --version
nix build github:foundationdb-rs/overlay#libfdb74
```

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

## Packages

The overlay (`overlays.default`) adds one attribute per FoundationDB series and per component.
`XY` is the series without the dot: `74` for 7.4, `80` for 8.0.

| Series | Packaged release | Client library | Server        | CLI        | Monitor        | Backup tools  | Everything       |
|--------|------------------|----------------|---------------|------------|----------------|---------------|------------------|
| 7.1    | 7.1.67           | `libfdb71`     | `fdbserver71` | `fdbcli71` | `fdbmonitor71` | `fdbbackup71` | `foundationdb71` |
| 7.2    | 7.2.9            | `libfdb72`     |               |            |                |               |                  |
| 7.3    | 7.3.81           | `libfdb73`     | `fdbserver73` | `fdbcli73` | `fdbmonitor73` | `fdbbackup73` | `foundationdb73` |
| 7.4    | 7.4.11           | `libfdb74`     | `fdbserver74` | `fdbcli74` | `fdbmonitor74` | `fdbbackup74` | `foundationdb74` |
| 8.0    | 8.0.1            | `libfdb80`     | `fdbserver80` | `fdbcli80` | `fdbmonitor80` | `fdbbackup80` | `foundationdb80` |

`fdbbackupXY` ships `fdbbackup` and the other names of that program: `fdbrestore`, `fdbdr`,
`backup_agent` and `dr_agent` (also `$out/libexec/backup_agent`). `foundationdbXY` is every
program of the series plus the client library in one package, see
[The combined package](#the-combined-package-and-nixos).

7.2 is the client library only. There is no unsuffixed `fdbserver` or `fdbcli`. The only
unsuffixed attribute is `libfdb`, a [frozen legacy alias](#the-unsuffixed-libfdb) of `libfdb71`:
prefer the suffixed names, and pick the same series for the three components (a
client only talks to a server of its own series, unless it is a
[multi-version client](#multi-version-client)). `libfdbMultiVersion` is the directory of
client libraries that one needs. Another release of a series is an
[`override`](#using-another-release-of-a-series) away.

The same packages are flake outputs under the same names (`packages.<system>.libfdb74`, `packages.<system>.libfdbMultiVersion`, ...),
restricted to the ones your system has; `nix flake show github:foundationdb-rs/overlay` lists
them. The flake also exposes `devShells.<system>.default` (`libfdb74`, `fdbserver74` and
`fdbcli74`) and a `formatter` (`nix fmt`).

## Supported platforms

| Versions      | x86_64-linux | aarch64-linux | aarch64-darwin (Apple Silicon) |
|---------------|:------------:|:-------------:|:------------------------------:|
| 7.1, 7.2      | yes          |               |                                |
| 7.3, 7.4, 8.0 | yes          | yes           | yes                            |

Building a package on a platform it does not support fails at evaluation with an explicit
error.

On Linux, packages wrap the standalone binaries from the GitHub release. On macOS they are
extracted from Apple's official installer (`FoundationDB-<version>_arm64.pkg`), so `fdbserver`
runs natively, no container needed. The programs are copied untouched (Apple's code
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

## Multi-version client

A client library only speaks the protocol of its own series, so an application linked against
`libfdb74` cannot reach a 7.3 cluster, and stops working the moment a cluster is upgraded
under it. FoundationDB's answer is the
[multi-version client](https://apple.github.io/foundationdb/api-general.html#multi-version-client):
the application links one library, the primary client, and loads the libraries of the other
versions at run time, picking the one that matches the cluster.

`libfdbMultiVersion` is the directory to load them from. It holds one library per series
packaged for your system:

```
$out/lib/foundationdb/multiversion/libfdb_c_<version>.so    # .dylib on macOS
```

with `<version>` the packaged release of each series (`libfdb_c_7.4.11.so`, ...).

Link the newest series you need as usual, and give the directory to the
`external_client_directory` network option, in code or through its environment variable:

```nix
devShells.${system}.default = pkgs.mkShell {
  packages = [ pkgs.libfdb74 ]; # the primary client

  FDB_NETWORK_OPTION_EXTERNAL_CLIENT_DIRECTORY =
    "${pkgs.libfdbMultiVersion}/${pkgs.libfdbMultiVersion.directory}";
};
```

To choose the versions, override `clients` with any `libfdb` packages, including
[overridden releases](#using-another-release-of-a-series):

```nix
pkgs.libfdbMultiVersion.override {
  clients = [
    pkgs.libfdb73
    pkgs.libfdb74
  ];
}
```

Three things to know, all checked by CI with a 7.4 primary against 7.1, 7.3 and 8.0 clusters:

- **Select an API version every library of the directory supports**, that is the one of its
  oldest library: 710 with the default directory on x86_64-linux, 730 with the two clients
  above. Each loaded library is asked for the API version of the application, and from API 730
  on a library that refuses makes `fdb_setup_network` fail (error 2204 or 2203). So keep
  only the series you run in `clients`: it is what lets you use a recent API version.
- **Set the environment variable for your application only.** Every FoundationDB program reads
  it: `fdbcli` started with the default directory in its environment fails with error 2204.
- **Expect one retryable error.** The first transaction sent to a cluster served by an external
  client fails once with `cluster_version_changed` (1039); a normal retry loop absorbs it.

The files are copies of the libraries, not symlinks, and must stay so if you build such a
directory yourself: FoundationDB resolves symlinks and then tells the libraries apart by file
name, so links to several `libfdb_c.so` load only one of them, silently.

With [foundationdb-rs](https://github.com/foundationdb-rs/foundationdb-rs), the API version
selected by default is the one of the cargo feature (740 for `fdb-7_4`). Lower it with
`FdbApiBuilder::default().set_runtime_version(710)` before booting, or build with the feature
of your oldest cluster. `Database::run` retries the 1039 error. See its
[`multi_version` example](https://github.com/foundationdb-rs/foundationdb-rs/blob/main/foundationdb/examples/multi_version.rs).

## The combined package and NixOS

`foundationdbXY` has the layout of the `foundationdb` package of nixpkgs: the programs in
`$out/bin` (`fdbserver`, `fdbcli`, `fdbmonitor`, `fdbbackup`, `fdbrestore`, `fdbdr`,
`backup_agent`, `dr_agent`), `$out/libexec/backup_agent`, the client library in the `lib`
output and the C headers in the `dev` output. It only links to the per-component packages. The
NixOS module of nixpkgs accepts it as is:

```nix
{
  nixpkgs.overlays = [ fdb-overlay.overlays.default ];

  services.foundationdb = {
    enable = true;
    package = pkgs.foundationdb74;
  };
}
```

nixpkgs builds its own `foundationdb` from source, for one series (7.3 at the time of
writing). Use this overlay when you need another series (7.1, 7.4, 8.0), an exact patch
release, the binaries Apple publishes rather than a rebuild, or macOS; use nixpkgs when you
want a from-source build. With the module, changing `package` to another series is a
FoundationDB upgrade: follow upstream's upgrade procedure, the module does not do it for you.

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
| Linux | `libfdb_c.<arch>.so`, `fdbserver.<arch>`, `fdbcli.<arch>`, `fdbmonitor.<arch>`, `fdbbackup.<arch>` (`<arch>` is `x86_64` or `aarch64`) |
| macOS | `FoundationDB-<version>_arm64.pkg`, the same hash for every package |

`foundationdbXY` has no `version` argument: override its components instead, for instance
`pkgs.foundationdb74.override { fdbserver = pkgs.fdbserver74.override { ... }; }`.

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

## Releases and support policy

`main` is always usable and is what `github:foundationdb-rs/overlay` gives you, but it is also
where breaking changes land. Releases are tags named `vMAJOR.MINOR.PATCH`, and each major also
has a moving `vMAJOR` tag that follows its latest release:

```nix
fdb-overlay.url = "github:foundationdb-rs/overlay/v1";      # latest 1.x, recommended
fdb-overlay.url = "github:foundationdb-rs/overlay/v1.0.0";  # one exact release
```

Your `flake.lock` pins the commit either way. With `v1`, `nix flake update` (or Dependabot)
brings the new FoundationDB patch releases and never crosses a breaking change.

| Bump | What changes |
|------|--------------|
| Major | Anything that can break a working setup: an attribute or a series removed or renamed, a path inside a package moved or removed (see [`libfdb` layout](#libfdb-layout)), a platform dropped for a series, an `override` argument removed, the meaning of an unsuffixed attribute changed. |
| Minor | Additions: a new series, package, platform or `override` argument. |
| Patch | The packaged release of a series moved to a newer upstream patch release, fixes, documentation. |

The packaged release of a series only moves forward, to the latest patch release upstream
publishes. It is not a breaking change: when you need one exact FoundationDB release, pin a
tag of the overlay or use an [`override`](#using-another-release-of-a-series).

### Which series are packaged

- A series is packaged from its first stable upstream release, and kept at least as long as
  upstream still publishes patch releases for it or
  [foundationdb-rs](https://github.com/foundationdb-rs/foundationdb-rs) still has a feature
  for it (`fdb-7_4`, ...).
- A series that meets neither condition can be dropped. That only happens in a major release,
  after the series was listed as deprecated below for at least one release. Its last
  packaged state stays available from the older tags.
- Platforms follow upstream: a series is packaged on a platform when upstream publishes
  binaries for it, among x86_64-linux, aarch64-linux and aarch64-darwin.
- CI runs against the `nixos-unstable` revision of `flake.lock`, updated weekly. Other nixpkgs
  revisions (through `follows`) are expected to work, without guarantee.

Deprecated, to be removed in v2:

- `libfdb72`: 7.2 was never a production series upstream, has no server packages here and no
  foundationdb-rs feature.

### The unsuffixed `libfdb`

`libfdb` is `libfdb71`, for the users who had it before the attributes carried their series.
It is frozen: it will never point at another series, because silently changing the client
library of an existing setup is the one thing an alias must not do. It stays for all of v1 and
may be removed in a later major. No other unsuffixed attribute will be added: name the series
you want.

### Cutting a release

Push a `vMAJOR.MINOR.PATCH` tag on a commit of `main` whose CI is green. The
[`Release`](./.github/workflows/release.yml) workflow then creates the GitHub release with
generated notes and moves the `vMAJOR` tag to it.

## Adding or bumping a version

Each series is one table in [`pkgs/sources`](./pkgs/sources) (`fdb_74.nix` for 7.4): the
version, plus the hashes of its release assets per system. The overlay attributes
(`libfdb74`, `fdbserver74`, `fdbcli74`, `fdbmonitor74`, `fdbbackup74`, `foundationdb74`) are generated from these files by
[`pkgs/default.nix`](./pkgs/default.nix), so a bump or a new series only touches `pkgs/sources`.

A patch bump is scripted:

```bash
scripts/update.sh          # every series, to its latest upstream release
scripts/update.sh 7.4      # one series
scripts/update.sh 7.4.11   # an exact release
```

It rewrites the table and the row of the table above from the `.sha256` files upstream
publishes next to each release asset, without downloading or building anything: `nix flake check`
(CI) then fetches and tests the new release. The
[`Bump FoundationDB`](./.github/workflows/bump.yml) workflow runs it weekly and opens one pull
request per outdated series.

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
- `check-multi-version-XY` checks the [multi-version client](#multi-version-client): the same
  C client, linked against `libfdb74` and loading `libfdbMultiVersion`, commits to a cluster of
  another series (7.1, 7.3 and 8.0 where they exist). `check-multi-version-override` does it
  with a directory of two chosen clients and API version 730.
- `check-monitor-XY` runs `foundationdbXY` the way the NixOS module does: `fdbmonitor`
  supervises one `fdbserver` and one `backup_agent`, then a key is backed up with `fdbbackup`,
  cleared and restored with `fdbrestore`. It also runs on macOS.
- `check-example-rust` builds the shell of the Rust example, links a Rust program against
  `libfdb_c` in it and runs it; `check-example-override` (x86_64-linux only) builds the shell of
  the override example.
- `check-meta` checks the metadata of every package (license, provenance, `meta.mainProgram`),
  and `check-devshell` builds the default shell.
- `check-format` checks that every Nix file is formatted; `nix fmt` formats them.
- `cluster-vm-test-XY` (x86_64-linux only, needs KVM) boots two NixOS VMs forming one cluster.
- `module-vm-test-XY` (x86_64-linux only, needs KVM) boots a NixOS VM with
  `services.foundationdb.package = foundationdbXY`.

CI runs these checks on the three supported systems for every pull request and push to `main`,
and once a week, so that a release asset removed upstream is noticed without waiting for a
pull request. It can also be started by hand from the Actions tab. A second job enters the shell
of each example as a flake of its own, with this checkout as `fdb-overlay` and the current
`nixos-unstable` (the examples have no lock file), which is what a new user gets.