read -s -p "MQTT password: " MQTT_PASS && echo
mosquitto_pub -h 127.0.0.1 -u iot_devices -P "$MQTT_PASS" -t testTopic -m "hello world!"
unset MQTT_PASS
