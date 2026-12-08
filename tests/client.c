/*
 * Minimal libfdb_c client for the `check-cluster-XY` flake checks.
 *
 * Usage: client <cluster-file>
 *
 * Reads the key `from-fdbcli` (written by fdbcli beforehand, expected value
 * `hello`) and writes `from-libfdb` = `world`. FDB_API_VERSION comes from
 * the command line (-DFDB_API_VERSION=740), so one file serves every series.
 */
#include <foundationdb/fdb_c.h>

#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void check(fdb_error_t err, const char *what) {
  if (err) {
    fprintf(stderr, "%s: %s (%d)\n", what, fdb_get_error(err), err);
    exit(1);
  }
}

static void *run_network(void *arg) {
  (void)arg;
  check(fdb_run_network(), "fdb_run_network");
  return NULL;
}

int main(int argc, char **argv) {
  if (argc != 2) {
    fprintf(stderr, "usage: %s <cluster-file>\n", argv[0]);
    return 2;
  }

  check(fdb_select_api_version(FDB_API_VERSION), "fdb_select_api_version");
  check(fdb_setup_network(), "fdb_setup_network");
  pthread_t network;
  if (pthread_create(&network, NULL, run_network, NULL) != 0) {
    fprintf(stderr, "pthread_create failed\n");
    return 1;
  }

  FDBDatabase *db;
  check(fdb_create_database(argv[1], &db), "fdb_create_database");
  FDBTransaction *tr;
  check(fdb_database_create_transaction(db, &tr), "fdb_database_create_transaction");

  /* Fail instead of hanging the build when the cluster is unreachable. */
  int64_t timeout_ms = 60000;
  check(fdb_transaction_set_option(tr, FDB_TR_OPTION_TIMEOUT, (const uint8_t *)&timeout_ms, sizeof(timeout_ms)),
        "fdb_transaction_set_option");

  const char *read_key = "from-fdbcli", *expected = "hello";
  FDBFuture *get = fdb_transaction_get(tr, (const uint8_t *)read_key, (int)strlen(read_key), 0);
  check(fdb_future_block_until_ready(get), "fdb_future_block_until_ready");
  fdb_bool_t present;
  const uint8_t *value;
  int value_length;
  check(fdb_future_get_value(get, &present, &value, &value_length), "fdb_future_get_value");
  if (!present || value_length != (int)strlen(expected) || memcmp(value, expected, value_length) != 0) {
    fprintf(stderr, "unexpected value for %s\n", read_key);
    return 1;
  }
  fdb_future_destroy(get);

  const char *write_key = "from-libfdb", *written = "world";
  fdb_transaction_set(tr, (const uint8_t *)write_key, (int)strlen(write_key), (const uint8_t *)written,
                      (int)strlen(written));
  FDBFuture *commit = fdb_transaction_commit(tr);
  check(fdb_future_block_until_ready(commit), "fdb_future_block_until_ready");
  check(fdb_future_get_error(commit), "fdb_transaction_commit");
  fdb_future_destroy(commit);

  fdb_transaction_destroy(tr);
  fdb_database_destroy(db);
  check(fdb_stop_network(), "fdb_stop_network");
  pthread_join(network, NULL);

  printf("read %s=%s, wrote %s=%s (API %d, library max %d)\n", read_key, expected, write_key, written,
         FDB_API_VERSION, fdb_get_max_api_version());
  return 0;
}
