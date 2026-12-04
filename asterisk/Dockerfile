FROM ubuntu:24.04
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends asterisk asterisk-modules tcpdump && rm -rf /var/lib/apt/lists/*
COPY *.conf /etc/asterisk/
COPY entrypoint.sh /entrypoint.sh
RUN sed -i 's/\r$//' /entrypoint.sh /etc/asterisk/*.conf
CMD ["sh", "/entrypoint.sh"]
