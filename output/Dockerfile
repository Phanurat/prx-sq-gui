FROM ubuntu:22.04

RUN apt-get update && \
    apt-get install -y squid apache2-utils && \
    apt-get clean

COPY squid.conf /etc/squid/squid.conf
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 15000-15099

ENTRYPOINT ["/entrypoint.sh"]
