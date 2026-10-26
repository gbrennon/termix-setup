# Termix server with Podman

This directory contains a rootless-Podman deployment for the Termix server.
The Termix Android app is a client: it signs in to this server and does not
run an SSH server locally.

## Prerequisites

- Fedora/Linux host with Podman installed.
- `podman-compose` or the Podman Compose plugin.
- The phone and server host on the same LAN or reachable VPN.

Check the installed tools:

```sh
podman --version
podman-compose --version
```

## Start the server

Validate the compose file, then start Termix:

```sh
podman-compose -f compose.yml config
podman-compose -f compose.yml up -d
podman ps --filter name=termix
```

The web server is published on port `8080`. Open `http://127.0.0.1:8080` on
the server for the initial setup and create the administrator account. Enable
the **SSH Terminal** plugin in **Plugins**.

The included `Containerfile` is an optional local image layer over the
official image. Build and use it only if you need that custom image:

```sh
podman build -t termix-local -f Containerfile .
podman run -d --name termix \
  --restart=unless-stopped \
  -p 8080:8080 \
  -v termix-data:/app/data:Z \
  termix-local
```

The compose healthcheck and optional `Containerfile` healthcheck use the
official image's internal endpoint (`127.0.0.1:30001/health`); the externally
published web port remains `8080`.

## Add an SSH host

In the Termix web UI:

1. Open **Manage → Hosts** and select **+**.
2. Enter the host name and address.
3. In **SSH**, enter port `22`, username, and either a password or private key.
4. Turn on the **Terminal** plugin section and save.
5. Select the host to test the SSH terminal.

The SSH connection is initiated by the Termix server container. If the target
SSH service runs on the Podman host, use the host's LAN address or
`host.containers.internal`, not `127.0.0.1`.

## Connect from Android

1. Find the server host's LAN address, for example with `ip address`.
2. In the Termix Android app (`com.karmaa.termix`), enter
   `http://<SERVER-LAN-IP>:8080`; do not enter `localhost` or `127.0.0.1` on
   the phone.
3. Sign in with the Termix administrator account.
4. Refresh the host list if the SSH Terminal action is not immediately
   visible, then select the configured host.

If the phone cannot connect, open TCP port `8080` in the host firewall as
appropriate for your network:

```sh
sudo firewall-cmd --add-port=8080/tcp --permanent
sudo firewall-cmd --reload
```

Do not expose the server directly to the public internet without
HTTPS/reverse-proxy protection. Back up the `termix-data` volume.

## Stop and inspect

```sh
podman-compose -f compose.yml logs -f termix
podman-compose -f compose.yml down
```

`down` removes the container and network but keeps the named `termix-data`
volume.
