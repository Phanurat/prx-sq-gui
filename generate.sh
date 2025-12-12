#!/bin/bash
set -e

htpasswd -cb /etc/squid/passwd "$SQUID_USER" "$SQUID_PASSWORD"
chown proxy:proxy /etc/squid/passwd

rm -f /etc/squid/squid.conf
touch /etc/squid/squid.conf

for PORT in $(seq $START_PORT $END_PORT); do
    echo "http_port 0.0.0.0:$PORT" >> /etc/squid/squid.conf
done

cat >> /etc/squid/squid.conf <<EOL2
auth_param basic program /usr/lib/squid/basic_ncsa_auth /etc/squid/passwd
auth_param basic realm Proxy
auth_param basic credentialsttl 2 hours

acl authenticated proxy_auth REQUIRED
http_access allow authenticated
http_access deny all

cache_log /var/log/squid/cache.log
cache_dir ufs /var/spool/squid 100 16 256
EOL2

echo "Fixing permissions..."
mkdir -p /var/spool/squid
mkdir -p /var/log/squid
chown -R proxy:proxy /var/spool/squid
chown -R proxy:proxy /var/log/squid
chmod -R 755 /var/spool/squid

echo "Initializing Squid cache directories..."
squid -z

rm -f /run/squid.pid
exec squid -N -d 1
