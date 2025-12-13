#!/bin/bash

# ใช้งาน: ./generate-all-ipv6.sh <จำนวน_proxy> <SQUID_USER> <SQUID_PASSWORD>
# ตัวอย่าง: ./generate-all-ipv6.sh 1000 phanurat 1234

# ===== ตรวจสอบ argument =====
if [ "$#" -ne 3 ]; then
  echo "Usage: ./generate-all-ipv6.sh <จำนวน_proxy> <SQUID_USER> <SQUID_PASSWORD>"
  exit 1
fi

TOTAL=$1
USER=$2
PASS=$3

if (( TOTAL % 100 != 0 || TOTAL <= 0 )); then
  echo "Error: จำนวน proxy ต้องเป็นหลัก 100 เช่น 100, 200, 300 ..."
  exit 1
fi

INSTANCES=$(( TOTAL / 100 ))
START_PORT=15000

mkdir -p output

# ================= docker-compose.yml =================
echo "version: '3.8'" > output/docker-compose.yml
echo "" >> output/docker-compose.yml
echo "services:" >> output/docker-compose.yml

for (( i=1; i<=INSTANCES; i++ )); do
    END_PORT=$(( START_PORT + 100 ))

    cat >> output/docker-compose.yml <<EOL
  squid$i:
    build: .
    container_name: squid$i
    env_file: instance$i.env
    ports:
      - "$START_PORT-$((END_PORT-1)):$START_PORT-$((END_PORT-1))"
    networks:
      - squidv6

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

# ================= networks =================
cat >> output/docker-compose.yml <<EOL
networks:
  squidv6:
    enable_ipv6: true
    ipam:
      config:
        - subnet: "fd00:dead:beef::/64"
EOL

# ================= Dockerfile =================
cat > output/Dockerfile <<EOL
FROM ubuntu:22.04

RUN apt-get update && \
    apt-get install -y squid apache2-utils && \
    apt-get clean

COPY squid.conf /etc/squid/squid.conf
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 15000-$((15000+TOTAL-1))

ENTRYPOINT ["/entrypoint.sh"]
EOL

# ================= entrypoint.sh =================
cat > output/entrypoint.sh <<'EOL'
#!/bin/bash
set -e

# Create password file
htpasswd -cb /etc/squid/passwd "$SQUID_USER" "$SQUID_PASSWORD"
chown proxy:proxy /etc/squid/passwd

# Build squid.conf dynamically
rm -f /etc/squid/squid.conf
touch /etc/squid/squid.conf

for PORT in $(seq $START_PORT $END_PORT); do
  echo "http_port 0.0.0.0:$PORT" >> /etc/squid/squid.conf
  echo "http_port [::]:$PORT" >> /etc/squid/squid.conf
done

cat >> /etc/squid/squid.conf <<EOL2
auth_param basic program /usr/lib/squid/basic_ncsa_auth /etc/squid/passwd
auth_param basic realm Proxy
auth_param basic credentialsttl 2 hours

acl authenticated proxy_auth REQUIRED
http_access allow authenticated
http_access deny all

# บังคับให้ออก IPv6
dns_v4_first off
tcp_outgoing_address ::/0

# ปิด cache_dir (เหมาะกับ Docker / VPS)
cache_dir null /tmp

cache_log /var/log/squid/cache.log
EOL2

rm -f /run/squid.pid
exec squid -N -d 1
EOL

chmod +x output/entrypoint.sh

# ================= squid.conf =================
cat > output/squid.conf <<EOL
# squid.conf template
# ports จะถูก generate ตอน runtime
EOL

echo "🎉 สร้างไฟล์ IPv6-ready เรียบร้อย!"
echo "ก่อนรัน ต้องเปิด IPv6 ใน Docker host ก่อน"
echo "จากนั้น: cd output && docker compose up -d"
