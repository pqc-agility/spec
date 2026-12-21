#!/usr/bin/env python3
"""Local access to the pqca-dev services: 127.0.0.1 only, one `kubectl exec` tunnel per connection.

`kubectl port-forward` ends for every client when one connection is reset, which PostgreSQL clients
do routinely; a NodePort would be reachable from the network. Traffic stays TLS end to end.

Usage: relay.py CONTEXT LOCAL_PORT=HOST:PORT ... -- COMMAND [ARGUMENT ...]
Listens while COMMAND runs and exits with its status.
"""

import shutil
import socket
import subprocess
import sys
import threading

# By name, not by shutil.which: Rancher Desktop's launcher on Windows refuses to run as "kubectl.EXE".
KUBECTL = "kubectl"


def serve(client: socket.socket, context: str, host: str, port: str) -> None:
    tunnel = subprocess.Popen(
        [KUBECTL, "--context", context, "-n", "pqca-dev", "exec", "-i", "relay-0", "--", "nc", host, port],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, bufsize=0,
    )

    def upstream() -> None:
        try:
            while data := client.recv(65536):
                tunnel.stdin.write(data)
        except OSError:
            pass
        try:
            tunnel.stdin.close()
        except OSError:
            pass

    threading.Thread(target=upstream, daemon=True).start()
    try:
        while data := tunnel.stdout.read(65536):
            client.sendall(data)
    except OSError:
        pass
    client.close()
    tunnel.kill()
    tunnel.wait()


def listen(local: int, context: str, host: str, port: str) -> None:
    server = socket.create_server(("127.0.0.1", local))

    def accept() -> None:
        while True:
            client, _ = server.accept()
            client.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            threading.Thread(target=serve, args=(client, context, host, port), daemon=True).start()

    threading.Thread(target=accept, daemon=True).start()


def main() -> int:
    split = sys.argv.index("--")
    context, *mappings = sys.argv[1:split]
    for mapping in mappings:
        local, target = mapping.split("=")
        listen(int(local), context, *target.split(":"))
    command = sys.argv[split + 1:]
    return subprocess.call([shutil.which(command[0]) or command[0], *command[1:]])


if __name__ == "__main__":
    sys.exit(main())
