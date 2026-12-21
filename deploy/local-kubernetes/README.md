# Local development environment (Kubernetes)

PostgreSQL 19 and OpenBao for development and tests on a local cluster such as Rancher Desktop: TLS on both, persistent storage, key material in OpenBao KV v2, and short-lived PostgreSQL users issued by OpenBao. Not a production deployment: one replica of each, a single unseal key kept on the computer, and the public test passwords of `dev-users.sql`.

```bash
bash deploy/local-kubernetes/pqca-dev.sh up               # create; after a restart: wait and unseal
bash deploy/local-kubernetes/pqca-dev.sh run <command>    # run a command with PQCA_TEST_* set
bash deploy/local-kubernetes/pqca-dev.sh status
bash deploy/local-kubernetes/pqca-dev.sh stop             # scale to zero, data kept; `start` resumes
```

* **Secrets** (unseal key, root token, passwords, server keys) are in `~/.pqca-dev` (`PQCA_DEV_HOME`), never in the repository. Losing `openbao-init.json` makes the OpenBao data unreadable.
* **Network:** cluster-internal services only. While `run` runs a command, `relay.py` listens on `127.0.0.1` (25432 PostgreSQL, 28210 OpenBao) and tunnels each connection through the cluster.
* **Commands receive** a two-hour OpenBao token limited to the test key paths and the three database roles, not the root token.
* **Remove everything:** `kubectl --context rancher-desktop delete namespace pqca-dev`, then delete `~/.pqca-dev`.

Files: `pqca-dev.yaml` (workloads), `pqca-dev.sh` (certificates, initialization, schema, policy pack, OpenBao configuration), `dev-users.sql` (copy of `ci/postgres-test-users.sql` in pqc-agility-rust).
