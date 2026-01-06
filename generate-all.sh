#!/bin/bash

# Usage: ./generate-all.sh <จำนวน_proxy> <SQUID_USER> <SQUID_PASSWORD>

if [ "$#" -ne 3 ]; then
  echo "Usage: ./generate-all.sh <จำนวน_proxy> <SQUID_USER> <SQUID_PASSWORD>"
  exit 1
fi

TOTAL=$1
USER=$2
PASS=$3

INSTANCES=$(( TOTAL / 100 ))
START_PORT=15000

mkdir -p output

# ===== docker-compose.yml =====
echo "version: '3.9'" > output/docker-compose.yml
echo "" >> output/docker-compose.yml
echo "services:" >> output/docker-compose.yml

for (( i=1; i<=INSTANCES; i++ )); do
    END_PORT=$(( START_PORT + 100 ))

    cat >> output/docker-compose.yml <<EOL
  squid$i:
    build: .
    container_name: squid$i
    env_file: instance$i.env
    network_mode: "host"
    volumes:
      - ./ipv6.list:/ipv6.list:ro

EOL

    # ===== instanceX.env =====
    cat > output/instance$i.env <<EOL
SQUID_USER=$USER
SQUID_PASSWORD=$PASS
START_PORT=$START_PORT
END_PORT=$((END_PORT-1))
EOL

    START_PORT=$END_PORT
done

# ===== Dockerfile =====
cat > output/Dockerfile <<EOL
FROM ubuntu:22.04

RUN apt-get update && \
    apt-get install -y squid apache2-utils && \
    apt-get clean

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
EOL

# ===== entrypoint.sh =====
cat > output/entrypoint.sh <<'EOL'
#!/bin/bash
set -e

# SQUID_USER, SQUID_PASSWORD, START_PORT, END_PORT มาจาก env

# สร้างไฟล์ password
htpasswd -cb /etc/squid/passwd "$SQUID_USER" "$SQUID_PASSWORD"
chown proxy:proxy /etc/squid/passwd

# โหลด IPv6 list
mapfile -t IPV6_ARRAY < /ipv6.list

# สร้าง squid.conf
rm -f /etc/squid/squid.conf
touch /etc/squid/squid.conf

i=0
for PORT in $(seq $START_PORT $END_PORT); do
  IPV6=${IPV6_ARRAY[$((i % ${#IPV6_ARRAY[@]}))]}
  echo "http_port 0.0.0.0:$PORT" >> /etc/squid/squid.conf
  echo "tcp_outgoing_address $IPV6 port $PORT" >> /etc/squid/squid.conf
  ((i++))
done

# Auth & ACL
cat >> /etc/squid/squid.conf <<EOL2
auth_param basic program /usr/lib/squid/basic_ncsa_auth /etc/squid/passwd
auth_param basic realm Proxy
auth_param basic credentialsttl 2 hours

acl authenticated proxy_auth REQUIRED
http_access allow authenticated
http_access deny all

cache_dir null /tmp
cache_log /var/log/squid/cache.log
EOL2

rm -f /run/squid.pid
exec squid -N -d 1
EOL

chmod +x output/entrypoint.sh

# ===== ipv6.list =====
cat > output/ipv6.list <<EOL
# ใส่ IPv6 ของ VPS 1 บรรทัด = 1 IPv6
2001:db8:abcd:1234::10
2001:db8:abcd:1234::11
2001:db8:abcd:1234::12
2001:db8:abcd:1234::13
2001:db8:abcd:1234::14
2402:1f00:8004:4d00::9c6d:6c1c
EOL

echo "🎉 สร้างทุกไฟล์เสร็จแล้ว! ไปที่ output/ แล้วรัน:"
echo "cd output && docker-compose up -d"
