# mqtt

## requirements

SONOFF Zigbee 3.0 USB Dongle Plus ZBDongle-P

<img src="./images/6052922441782201845.jpg" width="20%">

esp32c6 (mine is firebeetle 2 esp32c6) and aht20-f

<img src="./images/6052922441782201847.jpg" width="70%">

## mqtt setup

- https://randomnerdtutorials.com/how-to-install-mosquitto-broker-on-raspberry-pi/
- https://randomnerdtutorials.com/testing-mosquitto-broker-and-client-on-raspbbery-pi/

```shell
sudo apt install -y mosquitto mosquitto-clients
sudo systemctl enable mosquitto.service
systemctl status mosquitto
sudo apt install libmosquitto-dev
sudo apt install -y mosquitto-dev
sudo systemctl stop mosquitto
sudo /usr/sbin/mosquitto -v
sudo vim /etc/mosquitto/mosquitto.conf
sudo systemctl restart mosquitto
sudo mosquitto_passwd -c /etc/mosquitto/passwd fahmad
sudo chmod 0700 /etc/mosquitto/passwd
sudo vim /etc/mosquitto/mosquitto.conf
sudo chown mosquitto:mosquitto /etc/mosquitto/passwd
sudo chmod 600 /etc/mosquitto/passwd
sudo systemctl restart mosquitto
sudo systemctl status mosquitto
mosquitto_sub -d -t testTopic
```

## mqtt sub

```shell
mosquitto_sub -d -t testTopic
```

## mqtt pub

```shell
mosquitto_pub -h 192.168.68.116 -d -t testTopic -m "Hello world!" -u USERNAME -P PASSWORD
```

## zigbee

- https://www.zigbee2mqtt.io/guide/faq/

### USB dongle permission (rootless podman)

If Zigbee2MQTT fails to start with:

```text
Error: Permission denied, cannot open /dev/ttyUSB0
```

Check the device permissions and your groups:

```shell
ls -l /dev/ttyUSB0
id
```

`/dev/ttyUSB0` is normally owned by `root:dialout` with mode `660`. Under rootless Podman, `group_add: dialout` does not grant access to the host `dialout` group — container gid `20` maps to a host subgid instead. Fix it with one of these options.

#### Add user to dialout + keep-groups

1. Add your user to `dialout` and re-login (or run `newgrp dialout` for the current shell):

```shell
sudo usermod -aG dialout $USER
newgrp dialout
id -nG   # should include dialout
```

2. In `compose.yaml`, use `keep-groups` instead of `dialout`:

```yaml
    group_add:
      - keep-groups
```

3. Start the stack:

```shell
podman compose up
```

#### Alternative: udev rule

Give your user ownership of the dongle via a udev rule:

```shell
printf '%s\n' 'SUBSYSTEM=="tty", ATTRS{idVendor}=="10c4", ATTRS{idProduct}=="ea60", OWNER="fahmi", MODE="0660"' \
  | sudo tee /etc/udev/rules.d/99-zigbee-dongle.rules
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=tty
```

Then replug the dongle and verify with `ls -l /dev/ttyUSB0` (owner should be `fahmi`). Avoid `chmod 666`.

## secure frontend

Anyone who can reach the frontend has full control over Zigbee2MQTT, so it should not be exposed over plain HTTP. The frontend now requires a login token and serves HTTPS/WSS on port `8081`.

### Configuration

The `frontend` section in `configuration.yaml` (and the active `data/configuration.yaml`) is:

```yaml
frontend:
  enabled: true
  port: 8081
  host: 0.0.0.0
  base_url: /
  auth_token: '!secret.yaml frontend_auth_token'
  ssl_cert: /app/data/ssl/cert.pem
  ssl_key: /app/data/ssl/key.pem
```

- `auth_token`: requires the token on login/WebSocket connection. The token lives in `data/secret.yaml`, not in `configuration.yaml`.
- `ssl_cert` / `ssl_key`: enable HTTPS/WSS. The paths are container paths because `./data` is mounted at `/app/data`.
- `host: 0.0.0.0`: keep the frontend reachable on the LAN. Set `127.0.0.1` instead if it should only be accessed through a local reverse proxy.

### Files and permissions

| File | Purpose | Mode |
| --- | --- | --- |
| `data/secret.yaml` | Frontend auth token (`frontend_auth_token`) | `600` |
| `data/ssl/cert.pem` | Self-signed TLS certificate | `644` |
| `data/ssl/key.pem` | TLS private key | `600` |
| `data/configuration.yaml` | Active configuration with MQTT password/network key | `600` |
| `data/ssl/` | Certificate directory | `700` |

`data/` is ignored by git, so generated secrets and keys are not committed.

### Generate the auth token and self-signed certificate

This only needs to be done once (and again when the certificate expires or the host IP changes):

```shell
mkdir -p data/ssl
chmod 700 data/ssl

# Auth token (stored separately, readable only by the owner)
umask 077
printf "frontend_auth_token: '%s'\n" "$(openssl rand -hex 32)" > data/secret.yaml
chmod 600 data/secret.yaml

# Self-signed certificate with SANs for localhost, hostname and LAN IP
IP=$(hostname -I | awk '{print $1}')
openssl req -x509 -nodes -newkey rsa:2048 -sha256 -days 365 \
  -keyout data/ssl/key.pem \
  -out data/ssl/cert.pem \
  -subj "/CN=zigbee2mqtt.local" \
  -addext "subjectAltName=DNS:zigbee2mqtt.local,DNS:$(hostname),DNS:localhost,IP:${IP},IP:127.0.0.1"
chmod 600 data/ssl/key.pem
chmod 644 data/ssl/cert.pem
```

Restart Zigbee2MQTT after changing `configuration.yaml`:

```shell
podman compose restart zigbee2mqtt
```

Open `https://<host-ip>:8081` and log in with the token from:

```shell
cat data/secret.yaml
```

The certificate SAN must match the hostname or IP used in the browser. If the host IP changes, regenerate the certificate with the new IP.

### Verify

Check that HTTPS works and plain HTTP no longer serves the frontend:

```shell
curl -sk -o /dev/null -w 'https status=%{http_code}\n' https://localhost:8081/
curl -s -o /dev/null -w 'http status=%{http_code}\n' --max-time 3 http://localhost:8081/
openssl x509 -in data/ssl/cert.pem -noout -subject -ext subjectAltName -dates
```

The container log should show:

```text
Started frontend on port 0.0.0.0:8081
```

Because the certificate is self-signed, the browser will show a warning until you trust `data/ssl/cert.pem` or replace it with a certificate from a trusted CA (for example Let's Encrypt or `mkcert`). Alternatively, keep the frontend on localhost and terminate TLS at a reverse proxy such as Nginx.

For more details see https://www.zigbee2mqtt.io/guide/installation/14_securing.html
