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
