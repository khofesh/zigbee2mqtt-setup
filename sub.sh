read -s -p "MQTT password: " MQTT_PASS && echo
mosquitto_sub -h 127.0.0.1 -u iot_devices -P "$MQTT_PASS" -t testTopic
unset MQTT_PASS
