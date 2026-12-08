# Two NixOS VMs forming one cluster: fdbserver runs on each node as a systemd
# service under the `fdb` user, and fdbcli on node1 configures the database
# and reads back a key. Defaults to 7.4; flake.nix runs it for every series.
{
  pkgs,
  fdbserver ? pkgs.fdbserver74,
  fdbcli ? pkgs.fdbcli74,
  ...
}:

let
  port = 4500;
  node = address: {
    networking.firewall.enable = false;
    networking.interfaces.eth1.ipv4.addresses = [
      {
        inherit address;
        prefixLength = 24;
      }
    ];
    environment.systemPackages = [ fdbcli ];
    environment.etc."foundationdb/fdb.cluster".text = "docker:docker@192.168.1.1:${toString port}";

    users.users.fdb = {
      isSystemUser = true;
      group = "fdb";
    };
    users.groups.fdb = { };

    systemd.services.foundationdb = {
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      serviceConfig = {
        User = "fdb";
        Group = "fdb";
        StateDirectory = "foundationdb";
        LogsDirectory = "foundationdb";
        ExecStart = pkgs.lib.concatStringsSep " " [
          "${fdbserver}/bin/fdbserver"
          "--cluster-file /etc/foundationdb/fdb.cluster"
          "--datadir /var/lib/foundationdb/data"
          "--logdir /var/log/foundationdb"
          "--public-address ${address}:${toString port}"
        ];
        # The address of eth1 may not be assigned yet on the first start.
        Restart = "on-failure";
        RestartSec = 1;
      };
    };
  };
in
pkgs.testers.nixosTest {
  name = "fdb-cluster-test-${fdbserver.version}";
  nodes = {
    node1 = node "192.168.1.1";
    node2 = node "192.168.1.2";
  };

  testScript = ''
    start_all()
    node1.wait_for_unit("foundationdb.service")
    node2.wait_for_unit("foundationdb.service")
    node1.succeed("pgrep -u fdb fdbserver")
    node2.succeed("pgrep -u fdb fdbserver")

    # Each node must reach the fdbserver of the other one.
    node1.wait_for_open_port(${toString port}, "192.168.1.2")
    node2.wait_for_open_port(${toString port}, "192.168.1.1")

    node1.succeed("fdbcli --exec 'configure new single memory' --timeout 60")
    # The second process can take a moment to join: retry instead of failing
    # on the first status.
    node1.wait_until_succeeds(
        "fdbcli --exec 'status' --timeout 10 | grep 'FoundationDB processes - 2'", timeout=120
    )
    node1.log(node1.succeed("fdbcli --exec 'status' --timeout 10"))

    # The database may still be recovering after the second process joined
    # (the status above then reports its data as unknown), and a commit
    # caught by that recovery fails with commit_unknown_result (1021). The
    # write is idempotent: retry it.
    node1.wait_until_succeeds(
        "fdbcli --exec 'writemode on; set hello world' --timeout 10", timeout=60
    )
    node2.succeed("fdbcli --exec 'get hello' --timeout 10 | grep 'world'")
  '';
}
