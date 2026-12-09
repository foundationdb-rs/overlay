{
  description = "A flake to setup the client part and server for FoundationDB";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs supportedSystems (system: f system);
      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          overlays = [ self.overlays.default ];
        };

      # The packages of the overlay that exist on a system (7.1 and 7.2 are
      # x86_64-linux only, for instance). `packages` and every generated
      # check come from this set, so a new file in pkgs/sources is exposed
      # and checked without touching this file.
      availableFor =
        pkgs:
        let
          inherit (pkgs) lib;
          names = builtins.attrNames (
            import ./pkgs {
              inherit lib;
              inherit (pkgs) callPackage;
            }
          );
        in
        lib.filterAttrs (_: lib.meta.availableOn pkgs.stdenv.hostPlatform) (
          lib.genAttrs names (n: pkgs.${n})
        );
    in
    {
      # libfdbXY, fdbserverXY and fdbcliXY are generated from pkgs/sources
      # (see pkgs/default.nix).
      overlays.default =
        final: prev:
        import ./pkgs {
          inherit (prev) lib;
          inherit (final) callPackage;
        }
        // {
          # Frozen legacy alias: it never moves to another series, and can only
          # be removed in a major release (README, "Releases and support policy").
          libfdb = final.libfdb71;
        };

      # `nix build .#libfdb74`, `nix run github:foundationdb-rs/overlay#fdbcli74`:
      # the packages of the overlay, restricted to the ones this system has.
      packages = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
          available = availableFor pkgs;
        in
        available
        # The unversioned default of the overlay, where its series exists.
        // pkgs.lib.optionalAttrs (available ? libfdb71) { inherit (pkgs) libfdb; }
      );

      # A shell with the client library, server and CLI of 7.4, the latest
      # series foundationdb-rs supports: `nix develop github:foundationdb-rs/overlay`.
      devShells = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          default = pkgs.mkShell {
            packages = [
              pkgs.libfdb74
              pkgs.fdbserver74
              pkgs.fdbcli74
            ];
          };
        }
      );

      # `nix fmt` formats every Nix file of the repository.
      formatter = forAllSystems (system: (pkgsFor system).nixfmt-tree);

      # Add checks
      checks = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
          inherit (pkgs) lib;
          isX86Linux = system == "x86_64-linux";
          libName = if pkgs.stdenv.hostPlatform.isDarwin then "libfdb_c.dylib" else "libfdb_c.so";

          # The packages of the overlay that exist on this system, and the
          # series ("71", "74", ...) they belong to. Every check below is
          # generated from these lists.
          available = builtins.attrNames (availableFor pkgs);
          # Only names made of a prefix and digits: libfdbMultiVersion is not a series.
          seriesWith =
            prefix:
            lib.concatMap (
              n:
              let
                m = builtins.match "${prefix}([0-9]+)" n;
              in
              lib.optionals (m != null) m
            ) available;
          libSeries = seriesWith "libfdb";
          # Series that can run a cluster here: fdbserver and fdbcli both packaged.
          clusterSeries = lib.filter (s: lib.elem "fdbcli${s}" available) (seriesWith "fdbserver");
          perSeries =
            series: prefix: f:
            lib.listToAttrs (map (s: lib.nameValuePair "${prefix}-${s}" (f s "${prefix}-${s}")) series);

          # 7.1 and 7.2 publish no C headers; their clients are compiled
          # against the headers of the oldest series that has them, which
          # still accept the older API version.
          hasHeaders = pkg: lib.versionAtLeast pkg.version "7.3";
          # "7.4.6" -> "740", the API version of that series.
          apiVersion = pkg: with lib.versions; "${major pkg.version}${minor pkg.version}0";

          # The layout every libfdb package must have: the library in
          # $out/lib, its historical location $out/include still resolving,
          # and the setup hook pointing FDB_CLIENT_LIB_PATH at $out/lib.
          # Then load it: a program linked against the library, with the
          # package as only build input, must run and report the API version
          # of its series (no header needed, so this covers 7.1 and 7.2 too).
          checkLib =
            pkg: name:
            pkgs.runCommandCC name { buildInputs = [ pkg ]; } ''
              for path in "${pkg}/lib/${libName}" "${pkg}/include/${libName}"; do
                if [ ! -f "$path" ]; then
                  echo "Error: $path not found!"
                  exit 1
                fi
              done
              if [ "$FDB_CLIENT_LIB_PATH" != "${pkg}/lib" ]; then
                echo "Error: FDB_CLIENT_LIB_PATH is '$FDB_CLIENT_LIB_PATH', expected ${pkg}/lib"
                exit 1
              fi
              cat > main.c <<'EOF'
              #include <stdio.h>
              int fdb_get_max_api_version(void);
              int main(void) {
                printf("%d\n", fdb_get_max_api_version());
                return 0;
              }
              EOF
              $CC -Wall -Werror main.c -lfdb_c -o main
              ./main | tee $out
              if [ "$(cat $out)" != "${apiVersion pkg}" ]; then
                echo "Error: expected API version ${apiVersion pkg}"
                exit 1
              fi
            '';

          # Compile a C program against the shipped headers, link it against
          # libfdb_c and run it. The package is only a build input: no -I, no
          # -L, and no LD_LIBRARY_PATH/DYLD_LIBRARY_PATH at run time (patchelf
          # on Linux, install name + code signature on macOS).
          checkLink =
            pkg: name:
            pkgs.runCommandCC name { buildInputs = [ pkg ]; } ''
              test -f ${pkg}/include/foundationdb/fdb.options
              cat > main.c <<'EOF'
              #define FDB_API_VERSION ${apiVersion pkg}
              #include <foundationdb/fdb_c.h>
              #include <stdio.h>
              int main(void) {
                printf("%d\n", fdb_get_max_api_version());
                return fdb_get_max_api_version() >= FDB_API_VERSION ? 0 : 1;
              }
              EOF
              $CC -Wall -Werror main.c -lfdb_c -o main
              ./main | tee $out
            '';

          # Start a single-process cluster with fdbserver, write a key with
          # fdbcli, then run a C client linked against libfdb_c of the same
          # series: it must read that key and write another one, which fdbcli
          # reads back. Runs in the build sandbox, so it also works on macOS
          # where the NixOS VM tests below are not available.
          checkCluster =
            s: name:
            runClient {
              inherit name;
              server = s;
              libfdb = pkgs."libfdb${s}";
            };

          # The multi-version client: a C client linked against libfdb_c of the
          # primary series, which loads the other clients from `directory` (a
          # libfdbMultiVersion), must commit to a cluster of another series. It
          # cannot without them: a client only speaks the protocol of its own
          # series. `api` is the API version the client selects: every library
          # of the directory must support it.
          multiVersionPrimary = "74";
          checkMultiVersion =
            {
              server,
              directory,
              api ? oldestApiVersion directory.clients,
            }:
            name:
            runClient {
              inherit name server api;
              libfdb = pkgs."libfdb${multiVersionPrimary}";
              preRun = ''
                dir=${directory}/${directory.directory}
                ${lib.concatMapStrings (c: ''
                  lib=$dir/libfdb_c_${c.version}${pkgs.stdenv.hostPlatform.extensions.sharedLibrary}
                  # Real copies: FoundationDB would load only one of several
                  # links to files that are all named libfdb_c.so.
                  if [ ! -f "$lib" ] || [ -L "$lib" ]; then
                    echo "Error: $lib is missing or is a symlink"
                    exit 1
                  fi
                '') directory.clients}
                if [ "$(ls $dir | wc -l)" -ne ${toString (builtins.length directory.clients)} ]; then
                  echo "Error: unexpected files in $dir"
                  ls -l $dir
                  exit 1
                fi
              '';
              # For the client only: fdbcli reads this variable too, and
              # selects an API version the older libraries do not support.
              clientEnv = "FDB_NETWORK_OPTION_EXTERNAL_CLIENT_DIRECTORY=$dir";
            };
          oldestApiVersion = clients: lib.head (lib.sort lib.versionOlder (map apiVersion clients));

          # The body of the two checks above: a cluster of series `server`, and
          # tests/client.c linked against `libfdb`, selecting API version `api`.
          # `preRun` runs just before the client, which is started with the
          # environment variables of `clientEnv`.
          runClient =
            {
              name,
              server,
              libfdb,
              api ? apiVersion libfdb,
              preRun ? "",
              clientEnv ? "",
            }:
            let
              fdbserver = pkgs."fdbserver${server}";
              fdbcli = pkgs."fdbcli${server}";
              headers = if hasHeaders libfdb then libfdb else pkgs.libfdb73;
            in
            pkgs.runCommandCC name
              {
                buildInputs = [ libfdb ];
                __darwinAllowLocalNetworking = true;
              }
              ''
                export HOME=$TMPDIR
                $CC -Wall -Werror -DFDB_API_VERSION=${api} \
                  -I${headers}/include ${./tests/client.c} -lfdb_c -lpthread -o client

                mkdir -p data logs
                port=$((20000 + RANDOM % 20000))
                echo "test:test@127.0.0.1:$port" > fdb.cluster
                # --machine-id: without it fdbserver reads its machine id from a
                # host-global shared memory segment. macOS builds are not isolated
                # from each other, so two series checked at once would share that
                # segment, and 8.0 then exits with "Could not locate shared
                # memory - 'machineId'".
                ${fdbserver}/bin/fdbserver -p 127.0.0.1:$port -C fdb.cluster -d data -L logs \
                  --machine-id "$(printf '%016x' $port)" &
                server=$!
                trap 'kill $server' EXIT
                fdbcli() { ${fdbcli}/bin/fdbcli -C fdb.cluster --timeout 60 --exec "$1"; }
                fdbcli 'configure new single memory'
                fdbcli 'writemode on; set from-fdbcli hello'
                ${preRun}
                ${clientEnv} ./client fdb.cluster
                fdbcli 'get from-libfdb' | tee $out
                grep -q "world" $out
              '';

          # The combined package, used the way the NixOS module of nixpkgs uses
          # it: fdbmonitor supervises one fdbserver and one backup_agent, started
          # from $out/bin and $out/libexec. A key written with fdbcli is backed up
          # with fdbbackup (the agent does the work), cleared, and brought back
          # with fdbrestore. Also checks the `lib` and `dev` outputs.
          checkMonitor =
            s: name:
            let
              pkg = pkgs."foundationdb${s}";
            in
            pkgs.runCommand name { __darwinAllowLocalNetworking = true; } ''
              test -f ${pkg.lib}/lib/${libName}
              grep -q "FDB_CLIENT_LIB_PATH=${pkg.lib}/lib" ${pkg.dev}/nix-support/setup-hook
              ${lib.optionalString (hasHeaders pkg) "test -f ${pkg.dev}/include/foundationdb/fdb_c.h"}

              export HOME=$TMPDIR
              mkdir -p data logs backup
              port=$((20000 + RANDOM % 20000))
              echo "test:test@127.0.0.1:$port" > fdb.cluster
              # machine-id: see checkCluster.
              cat > foundationdb.conf <<EOF
              [general]
              cluster-file = $PWD/fdb.cluster
              restart-delay = 1

              [fdbserver]
              command = ${pkg}/bin/fdbserver
              public-address = 127.0.0.1:\$ID
              listen-address = public
              datadir = $PWD/data/\$ID
              logdir = $PWD/logs
              machine-id = $(printf '%016x' $port)

              [fdbserver.$port]

              [backup_agent]
              command = ${pkg}/libexec/backup_agent
              logdir = $PWD/logs

              [backup_agent.1]
              EOF
              ${pkg}/bin/fdbmonitor --conffile $PWD/foundationdb.conf --lockfile $PWD/fdbmonitor.pid &
              monitor=$!
              trap 'kill $monitor; wait $monitor || true' EXIT
              fdbcli() { ${pkg}/bin/fdbcli -C fdb.cluster --timeout 60 --exec "$1"; }
              fdbcli 'configure new single memory'
              fdbcli 'writemode on; set from-fdbcli hello'

              ${pkg}/bin/fdbbackup start -C fdb.cluster -d "file://$PWD/backup" -w
              fdbcli 'writemode on; clearrange "" \xff'
              fdbcli 'get from-fdbcli' | grep -q "not found"
              url=$(${pkg}/bin/fdbbackup list -b "file://$PWD/backup" | grep '^file://' | head -n 1)
              ${pkg}/bin/fdbrestore start --dest-cluster-file fdb.cluster -r "$url" -w
              fdbcli 'get from-fdbcli' | tee $out
              grep -q "hello" $out
            '';

          # Every package of the overlay available on this system declares
          # where it comes from, and every program can be run with
          # `lib.getExe` / `nix run`. Evaluation fails otherwise.
          checkMeta =
            let
              checkOne =
                n:
                let
                  inherit (pkgs.${n}) meta;
                in
                assert lib.assertMsg (meta.license == lib.licenses.asl20) "${n}: meta.license";
                assert lib.assertMsg (
                  meta.sourceProvenance == [ lib.sourceTypes.binaryNativeCode ]
                ) "${n}: meta.sourceProvenance";
                assert lib.assertMsg (
                  meta ? description && meta ? homepage
                ) "${n}: meta.description / meta.homepage";
                assert lib.assertMsg (
                  lib.hasPrefix "libfdb" n || lib.getExe pkgs.${n} == "${pkgs.${n}}/bin/${meta.mainProgram}"
                ) "${n}: meta.mainProgram";
                n;
            in
            pkgs.writeText "check-meta" (lib.concatLines (map checkOne available));

          # Another release of a series: `override { version; hash; }` works
          # the same way on the three kinds of packages. `hash` is per system,
          # so these checks are pinned to x86_64-linux.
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
          # The historical way, libfdb only: still supported.
          libfdb7149Legacy = pkgs.libfdb71.overrideAttrs (
            finalAttrs: previousAttrs: {
              version = "7.1.49";
              sha256 = "7464326281f8d3d6bad2e4fe85f494e84cd54a842fbed237c1fcbe3f1387f9d1";
            }
          );
          # Overridden headers: the hashes of the packaged release given by
          # hand, as a user would for a release that is not packaged.
          libfdb74Headers = pkgs.libfdb74.override {
            headers = { inherit ((import ./pkgs/sources/fdb_74.nix).headers) tarball types; };
          };

          # The flakes of ./examples, evaluated with this checkout as their
          # `fdb-overlay` input and the nixpkgs of this flake: what a user gets
          # with `inputs.nixpkgs.follows`.
          exampleShell =
            name:
            ((import ./examples/${name}/flake.nix).outputs {
              inherit nixpkgs;
              fdb-overlay = self;
            }).devShells.${system}.default;

          # Build the Rust example the way a crate is built in its shell: a
          # program declaring `#[link(name = "fdb_c")]`, linked through
          # FDB_CLIENT_LIB_PATH like foundationdb-sys does, then run with the
          # environment of the shell. Also checks the server and CLI are there.
          checkExampleRust = (exampleShell "rust").overrideAttrs {
            name = "check-example-rust";
            buildPhase = ''
              cat > main.rs <<'EOF'
              #[link(name = "fdb_c")]
              unsafe extern "C" {
                  fn fdb_get_max_api_version() -> i32;
              }
              fn main() {
                  println!("{}", unsafe { fdb_get_max_api_version() });
              }
              EOF
              rustc main.rs -L "native=$FDB_CLIENT_LIB_PATH" -o main
              test -n "$LIBCLANG_PATH"
              cargo --version
              fdbserver --version
              fdbcli --version
              ./main | tee $out
              grep -qx 740 $out
            '';
          };

          # The overridden binary must be the requested release, and overriding
          # `version` without `hash` must fail at evaluation (not with a hash
          # mismatch after a download).
          checkBinaryVersion =
            pkg: name:
            assert lib.assertMsg (pkg.version == "7.1.49") "${name}: version not overridden";
            assert lib.assertMsg (
              !(builtins.tryEval (pkgs.${pkg.pname + "71"}.override { version = "7.1.49"; }).drvPath).success
            ) "${name}: overriding version without hash must fail";
            pkgs.runCommand name { } ''
              ${lib.getExe pkg} --version | tee $out
              grep -q "7\.1\.49" $out
            '';
        in
        # One set of checks per series packaged for this system (7.1 and 7.2
        # only exist on x86_64-linux, and 7.2 has no server).
        perSeries libSeries "check-simple" (s: checkLib pkgs."libfdb${s}")
        // perSeries (lib.filter (s: hasHeaders pkgs."libfdb${s}") libSeries) "check-link" (
          s: checkLink pkgs."libfdb${s}"
        )
        // perSeries clusterSeries "check-cluster" checkCluster
        # The multi-version client, against every other series that can run a
        # cluster here, with the default directory (every series)...
        // perSeries (lib.remove multiVersionPrimary clusterSeries) "check-multi-version" (
          s:
          checkMultiVersion {
            server = s;
            directory = pkgs.libfdbMultiVersion;
          }
        )
        // perSeries (seriesWith "foundationdb") "check-monitor" checkMonitor
        // {
          check-meta = checkMeta;
          # Every Nix file is formatted the way `nix fmt` formats it.
          check-format = pkgs.runCommand "check-format" { nativeBuildInputs = [ pkgs.nixfmt ]; } ''
            cd ${self}
            find . -name '*.nix' -exec nixfmt --check {} +
            touch $out
          '';
          # Build the default shell: `nix flake check` only evaluates it.
          check-devshell = self.devShells.${system}.default;
          # The examples: their shells must build, and the Rust one must link.
          check-example-rust = checkExampleRust;
          # ... and with a chosen list of clients, which allows a newer API version.
          check-multi-version-override = checkMultiVersion {
            server = "73";
            directory = pkgs.libfdbMultiVersion.override {
              clients = [
                pkgs.libfdb73
                pkgs."libfdb${multiVersionPrimary}"
              ];
            };
          } "check-multi-version-override";
        }
        // lib.optionalAttrs isX86Linux (
          {
            check-simple = checkLib pkgs.libfdb "check-simple"; # Checks default (libfdb71)
            check-override = checkLib libfdb7149 "check-override"; # Checks the overridden 7.1.49
            check-override-legacy = checkLib libfdb7149Legacy "check-override-legacy";
            check-override-headers = checkLink libfdb74Headers "check-override-headers";
            check-override-fdbserver = checkBinaryVersion fdbserver7149 "check-override-fdbserver";
            check-override-fdbcli = checkBinaryVersion fdbcli7149 "check-override-fdbcli";
            # Its hashes are the x86_64-linux ones.
            check-example-override = exampleShell "override";
          }
          # NixOS VM tests (they need a Linux host with KVM): a two-node
          # cluster for every series.
          // perSeries clusterSeries "cluster-vm-test" (
            s: _:
            pkgs.callPackage ./tests/cluster.nix {
              fdbserver = pkgs."fdbserver${s}";
              fdbcli = pkgs."fdbcli${s}";
            }
          )
          # The NixOS module of nixpkgs with every combined package.
          // perSeries (seriesWith "foundationdb") "module-vm-test" (
            s: _: pkgs.callPackage ./tests/module.nix { foundationdb = pkgs."foundationdb${s}"; }
          )
        )
      );
    };
}
