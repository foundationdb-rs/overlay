# The NixOS module of nixpkgs (`services.foundationdb`) running a combined
# `foundationdbXY` package of the overlay: fdbmonitor starts fdbserver and a
# backup agent from the package, and the module's own postStart configures
# the database with the package's fdbcli.
{
  pkgs,
  foundationdb ? pkgs.foundationdb74,
  ...
}:

pkgs.testers.nixosTest {
  name = "fdb-module-test-${foundationdb.version}";
  nodes.machine = {
    # The single-process cluster of the test needs more than the default 1 GiB.
    virtualisation.memorySize = 4096;
    services.foundationdb = {
      enable = true;
      package = foundationdb;
      serverProcesses = 1;
      backupProcesses = 1;
    };
  };

  testScript = ''
    machine.wait_for_unit("foundationdb.service")
    machine.succeed("pgrep fdbmonitor")
    machine.wait_until_succeeds("pgrep fdbserver", timeout=60)
    machine.wait_until_succeeds("pgrep backup_agent", timeout=60)

    # fdbcli comes from the package, through environment.systemPackages.
    machine.wait_until_succeeds(
        "fdbcli --exec 'status' --timeout 10 | grep 'FoundationDB processes - 1'", timeout=120
    )
    machine.wait_until_succeeds(
        "fdbcli --exec 'writemode on; set hello world' --timeout 10", timeout=60
    )
    machine.succeed("fdbcli --exec 'get hello' --timeout 10 | grep 'world'")
    machine.succeed("fdbbackup status | grep -i 'backup'")
  '';
}
