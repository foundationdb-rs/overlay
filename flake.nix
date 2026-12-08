{
  description = "A flake to setup the client part and server for FoundationDB";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
      forAllSystems = f: nixpkgs.lib.genAttrs supportedSystems (system: f system);
      pkgsFor = system: import nixpkgs { inherit system; overlays = [ self.overlays.default ]; };
    in
    {
      # libfdbXY, fdbserverXY and fdbcliXY are generated from pkgs/sources
      # (see pkgs/default.nix).
      overlays.default = final: prev:
        import ./pkgs { inherit (prev) lib; inherit (final) callPackage; } // {
          # Keep default libfdb to 7.1 to avoid breaking current user
          libfdb = final.libfdb71;
        };

      # Add checks
      checks = forAllSystems (system:
        let
          pkgs = pkgsFor system;
          inherit (pkgs) lib;
          isX86Linux = system == "x86_64-linux";
          libName = if pkgs.stdenv.hostPlatform.isDarwin then "libfdb_c.dylib" else "libfdb_c.so";

          # The layout every libfdb package must have: the library in
          # $out/lib, its historical location $out/include still resolving,
          # and the setup hook pointing FDB_CLIENT_LIB_PATH at $out/lib.
          checkLib = pkg: name: pkgs.runCommand name { buildInputs = [ pkg ]; } ''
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
            touch $out
          '';

          # Compile a C program against the shipped headers, link it against
          # libfdb_c and run it. The package is only a build input: no -I, no
          # -L, and no LD_LIBRARY_PATH/DYLD_LIBRARY_PATH at run time (patchelf
          # on Linux, install name + code signature on macOS).
          checkLink = pkg: name: pkgs.runCommandCC name { buildInputs = [ pkg ]; } ''
            test -f ${pkg}/include/foundationdb/fdb.options
            cat > main.c <<'EOF'
            #define FDB_API_VERSION 730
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

          # Start a single-process cluster with fdbserver, then write and read
          # a key with fdbcli. Runs in the build sandbox, so it also works on
          # macOS where the NixOS VM tests below are not available.
          checkCluster = fdbserver: fdbcli: name: pkgs.runCommand name { __darwinAllowLocalNetworking = true; } ''
            export HOME=$TMPDIR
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
            fdbcli() { ${fdbcli}/bin/fdbcli -C fdb.cluster --timeout 30 --exec "$1"; }
            fdbcli 'configure new single memory'
            fdbcli 'writemode on; set hello world'
            fdbcli 'get hello' | tee $out
            grep -q world $out
          '';

          # Every package of the overlay available on this system declares
          # where it comes from, and every program can be run with
          # `lib.getExe` / `nix run`. Evaluation fails otherwise.
          checkMeta =
            let
              names = builtins.attrNames (import ./pkgs { inherit lib; inherit (pkgs) callPackage; });
              available = lib.filter (n: lib.meta.availableOn pkgs.stdenv.hostPlatform pkgs.${n}) names;
              checkOne = n:
                let inherit (pkgs.${n}) meta; in
                assert lib.assertMsg (meta.license == lib.licenses.asl20) "${n}: meta.license";
                assert lib.assertMsg (meta.sourceProvenance == [ lib.sourceTypes.binaryNativeCode ]) "${n}: meta.sourceProvenance";
                assert lib.assertMsg (meta ? description && meta ? homepage) "${n}: meta.description / meta.homepage";
                assert lib.assertMsg (lib.hasPrefix "libfdb" n || lib.getExe pkgs.${n} == "${pkgs.${n}}/bin/${meta.mainProgram}") "${n}: meta.mainProgram";
                n;
            in
            pkgs.writeText "check-meta" (lib.concatLines (map checkOne available));

          # Override check needs specific logic
          libfdb7149_override = pkgs.libfdb71.overrideAttrs (finalAttrs: previousAttrs: {
            version = "7.1.49";
            sha256 = "7464326281f8d3d6bad2e4fe85f494e84cd54a842fbed237c1fcbe3f1387f9d1";
          });
        in
        {
          fdbserver-help-73 = pkgs.runCommand "fdbserver-help-check-73" { } ''
            ${pkgs.fdbserver73}/bin/fdbserver --help > $out
          '';
          fdbserver-help-74 = pkgs.runCommand "fdbserver-help-check-74" { } ''
            ${pkgs.fdbserver74}/bin/fdbserver --help > $out
          '';
          fdbserver-help-80 = pkgs.runCommand "fdbserver-help-check-80" { } ''
            ${pkgs.fdbserver80}/bin/fdbserver --help > $out
          '';

          fdbcli-help-73 = pkgs.runCommand "fdbcli-help-check-73" { } ''
            ${pkgs.fdbcli73}/bin/fdbcli --help > $out
          '';
          fdbcli-help-74 = pkgs.runCommand "fdbcli-help-check-74" { } ''
            ${pkgs.fdbcli74}/bin/fdbcli --help > $out
          '';
          fdbcli-help-80 = pkgs.runCommand "fdbcli-help-check-80" { } ''
            ${pkgs.fdbcli80}/bin/fdbcli --help > $out
          '';

          check-simple-73 = checkLib pkgs.libfdb73 "check-simple-73";
          check-simple-74 = checkLib pkgs.libfdb74 "check-simple-74";
          check-simple-80 = checkLib pkgs.libfdb80 "check-simple-80";

          check-link-73 = checkLink pkgs.libfdb73 "check-link-73";
          check-link-74 = checkLink pkgs.libfdb74 "check-link-74";
          check-link-80 = checkLink pkgs.libfdb80 "check-link-80";

          check-meta = checkMeta;

          check-cluster-74 = checkCluster pkgs.fdbserver74 pkgs.fdbcli74 "check-cluster-74";
          check-cluster-80 = checkCluster pkgs.fdbserver80 pkgs.fdbcli80 "check-cluster-80";
        }
        # 7.1 and 7.2 are only packaged for x86_64-linux, and the NixOS VM
        # tests need a Linux host with KVM.
        // lib.optionalAttrs isX86Linux {
          fdbserver-help-71 = pkgs.runCommand "fdbserver-help-check-71" { } ''
            ${pkgs.fdbserver71}/bin/fdbserver --help > $out
          '';
          fdbcli-help-71 = pkgs.runCommand "fdbcli-help-check-71" { } ''
            ${pkgs.fdbcli71}/bin/fdbcli --help > $out
          '';

          check-simple = checkLib pkgs.libfdb "check-simple"; # Checks default (libfdb71)
          check-simple-71 = checkLib pkgs.libfdb71 "check-simple-71";
          check-simple-72 = checkLib pkgs.libfdb72 "check-simple-72";
          check-override = checkLib libfdb7149_override "check-override"; # Checks the overridden 7.1.49

          # VM Tests
          standalone-vm-test = pkgs.callPackage ./tests/standalone.nix { };
          standalone-vm-test-80 = pkgs.callPackage ./tests/standalone.nix {
            fdbserver = pkgs.fdbserver80;
            fdbcli = pkgs.fdbcli80;
          };
          cluster-vm-test = pkgs.callPackage ./tests/cluster.nix { };
        }
      );
    };
}
