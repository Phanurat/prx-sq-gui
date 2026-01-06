#!/bin/bash

# Usage: ./generate-all.sh <จำนวน_proxy> <SQUID_USER> <SQUID_PASSWORD>

if [ "$#" -ne 3 ]; then
    echo "Usage: ./generate-all.sh <จำนวน_proxy> <SQUID_USER> <SQUID_PASSWORD>"
    exit 1
fi

TOTAL=$1
USER=$2
PASS=$3
START_PORT=15000

mkdir -p output

# ===== ipv6.list =====
echo "🌐 สร้างไฟล์ ipv6.list"
cat > output/ipv6.list <<EOL
2402:1f00:8004:4d00::000
2402:1f00:8004:4d00::001
2402:1f00:8004:4d00::002
2402:1f00:8004:4d00::003
2402:1f00:8004:4d00::004
2402:1f00:8004:4d00::005
2402:1f00:8004:4d00::006
2402:1f00:8004:4d00::007
2402:1f00:8004:4d00::008
2402:1f00:8004:4d00::009
# เพิ่มตามจำนวน TOTAL port ที่ต้องการ
EOL

# ===== assign IPv6 บน host =====
echo "🌐 กำลัง assign IPv6 ลง host..."
while read IPV6; do
    [[ "$IPV6" =~ ^# ]] && continue
    ip -6 addr add $IPV6/128 dev eth0 2>/dev/null || true
done < output/ipv6.list
echo "✅ Assign IPv6 เสร็จแล้ว"
ip -6 addr show eth0 | grep global

# ===== docker-compose.yml =====
echo "🌐 สร้าง docker-compose.yml"
echo "version: '3.9'" > output/docker-compose.yml
echo "" >> output/docker-compose.yml
echo "services:" >> output/docker-compose.yml
echo "  squid1:" >> output/docker-compose.yml
echo "    build: ." >> output/docker-compose.yml
echo "    container_name: squid1" >> output/docker-compose.yml
echo "    env_file: instance.env" >> output/docker-compose.yml
echo "    network_mode: host" >> output/docker-compose.yml
echo "    volumes:" >> output/docker-compose.yml
echo "      - ./ipv6.list:/ipv6.list:ro" >> output/docker-compose.yml

# ===== instance.env =====
echo "🌐 สร้าง instance.env"
cat > output/instance.env <<EOL
SQUID_USER=$USER
SQUID_PASSWORD=$PASS
START_PORT=$START_PORT
END_PORT=$((START_PORT + TOTAL - 1))
EOL

# ===== Dockerfile =====
echo "🌐 สร้าง Dockerfile"
cat > output/Dockerfile <<'EOL'
FROM ubuntu:22.04

RUN apt-get update && \
    apt-get install -y squid apache2-utils && \
    apt-get clean

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
EOL

# ===== entrypoint.sh =====
echo "🌐 สร้าง entrypoint.sh"
cat > output/entrypoint.sh <<'EOL'
#!/bin/bash
set -e

# Load environment
START_PORT=${START_PORT}
END_PORT=${END_PORT}
SQUID_USER=${SQUID_USER}
SQUID_PASSWORD=${SQUID_PASSWORD}

# ===== สร้างไฟล์ password =====
htpasswd -cb /etc/squid/passwd "$SQUID_USER" "$SQUID_PASSWORD"
chown proxy:proxy /etc/squid/passwd

# ===== โหลด IPv6 list =====
mapfile -t IPV6_ARRAY < /ipv6.list

# ===== Assign IPv6 บน host =====
for IPV6 in "${IPV6_ARRAY[@]}"; do
    [[ "$IPV6" =~ ^# ]] && continue
    ip -6 addr add $IPV6/128 dev eth0 2>/dev/null || true
done

# ===== สร้าง squid.conf =====
rm -f /etc/squid/squid.conf
touch /etc/squid/squid.conf

PORT=$START_PORT
for IPV6 in "${IPV6_ARRAY[@]}"; do
    [[ "$IPV6" =~ ^# ]] && continue
    echo "http_port [::]:$PORT" >> /etc/squid/squid.conf
    echo "tcp_outgoing_address $IPV6" >> /etc/squid/squid.conf
    ((PORT++))
done

# ===== Auth & ACL =====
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

# ===== Remove PID & start squid =====
rm -f /run/squid.pid
exec squid -N -d 1
EOL

chmod +x output/entrypoint.sh

echo "🎉 สร้างทุกไฟล์เสร็จแล้ว!"
echo "ไปที่ output/ แล้วรัน:"
echo "cd output && docker-compose up -d"
