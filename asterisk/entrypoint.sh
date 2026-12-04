#!/bin/sh
set -e
CONTAINER_IP=$(hostname -i | awk '{print $1}')
sed -i "s/__HOST_IP__/$HOST_IP/g; s/__CONTAINER_IP__/$CONTAINER_IP/g; s/__SIP_PASSWORD__/$SIP_PASSWORD/g" /etc/asterisk/pjsip.conf /etc/asterisk/rtp.conf
exec asterisk -f -vvv
