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

## Start at boot

The deployment is configured as a rootless systemd user service at
`~/.config/systemd/user/termix.service`. User lingering keeps the service
manager running after logout and during normal boot:

```sh
loginctl enable-linger "$USER"
systemctl --user daemon-reload
systemctl --user enable --now termix.service
```

Check the service and container:

```sh
systemctl --user status termix.service
podman ps --filter name=termix
journalctl --user -u termix.service -n 20 --no-pager
```

The service runs `podman-compose up -d` at boot and stops the Compose stack
when the user service is stopped. The Compose `restart: unless-stopped`
policy also restarts the container if its process exits.

## Install boot startup on another PC

Copy this directory to the other PC. Install Podman and either
`podman-compose` or the Podman Compose plugin, then run the installer as the
target non-root user from any working directory:

```sh
cd /path/to/termix-setup
./scripts/install-termix-boot.sh
```

The script resolves its own directory, writes the systemd user unit for that
installation, enables user lingering, validates Compose, and starts Termix.
It is safe to run again after copying the directory to a new location; the
unit is rewritten with the new absolute paths.

The installation path must contain only letters, numbers, `_`, `.`, `/`, and
`-` because those paths are written into the systemd unit.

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
5. Set **Connect from** to **Termix server** when the server container should
   open the SSH connection.
6. Select the host to test the SSH terminal.

The SSH connection is initiated by the Termix server container, not by the
browser or Android app. If the target SSH service runs on the Podman host, use
the host's LAN address or `host.containers.internal`, never `127.0.0.1`.

On Fedora with rootless Podman, allow SSH only from the Podman bridge. Find the
bridge subnet and add a persistent firewalld rule:

```sh
podman network inspect termix-setup_default --format '{{range .subnets}}{{.subnet}}{{end}}'
sudo firewall-cmd --zone=public \\
  --add-rich-rule='rule family=ipv4 source address=10.89.5.0/24 service name=ssh accept' \\
  --permanent
sudo firewall-cmd --reload
```

Replace `10.89.5.0/24` with the subnet printed by the first command. Verify the
container can reach SSH before testing Termix:

```sh
podman exec termix sh -lc 'timeout 3 sh -c "</dev/tcp/192.168.0.14/22"'
```

A successful command produces no output and exits with status `0`. The Termix
server log should then show an SSH authentication result instead of
`ECONNREFUSED`. If it reports authentication failure after that, test the same
username and credential directly with `ssh`; check the SSH username, port,
password, private-key contents, key passphrase, and server-side
`PasswordAuthentication` or `PubkeyAuthentication` settings.

## Connect from Android

The official Termix Android app can work without a server, or it can link to
this server. For synchronized hosts and server plugins:

1. Put the phone and workstation on the same LAN or VPN.
2. In the app, choose **Link a Termix server**.
3. Enter `http://<SERVER-LAN-IP>:8080`; do not enter `localhost` or
   `127.0.0.1` on the phone.
4. Sign in with the Termix administrator account.
5. In the host editor, set **Connect from** to **Termix server** for server-side
   SSH, **This phone** for direct phone-side SSH, or **Automatic** to choose
   based on reachability.

If the phone cannot connect, open TCP port `8080` in the host firewall as
appropriate for your network:

```sh
sudo firewall-cmd --add-port=8080/tcp --permanent
sudo firewall-cmd --reload
```

The app's local host database is encrypted on the phone. Use **Settings →
Backup and data** for local exports. Do not expose the server directly to the
public internet without HTTPS or a reverse proxy.

Back up the `termix-data` volume.

## Stop and inspect

```sh
podman-compose -f compose.yml logs -f termix
podman-compose -f compose.yml down
```

`down` removes the container and network but keeps the named `termix-data`
volume.
