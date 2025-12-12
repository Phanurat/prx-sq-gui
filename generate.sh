#!/bin/bash

# ตรวจสอบ argument
if [ "$#" -ne 3 ]; then
  echo "Usage: ./generate.sh <จำนวน_proxy> <SQUID_USER> <SQUID_PASSWORD>"
  exit 1
fi

TOTAL_PROXIES=$1
USER=$2
PASSWORD=$3

# ตรวจสอบจำนวน proxy ต้องเป็นหลัก 100
if (( TOTAL_PROXIES % 100 != 0 || TOTAL_PROXIES <= 0 )); then
  echo "Error: จำนวน proxy ต้องเป็นหลัก 100 และมากกว่า 0"
  exit 1
fi

INSTANCES=$(( TOTAL_PROXIES / 100 ))
START_PORT=15000

mkdir -p output

# สร้าง docker-compose.yml
cat > output/docker-compose.yml <<EOL
version: '3'
services:
EOL

for (( i=1; i<=INSTANCES; i++ )); do
  END_PORT=$(( START_PORT + 99 ))

  cat >> output/docker-compose.yml <<EOL
  squid$i:
    build:
      context: ./output
    container_name: squid$i
    env_file: instance$i.env
    ports:
      - "$START_PORT-$END_PORT:$START_PORT-$END_PORT"

EOL

  # สร้าง .env
  cat > output/instance$i.env <<EOL
SQUID_USER=$USER
SQUID_PASSWORD=$PASSWORD
START_PORT=$START_PORT
END_PORT=$END_PORT
EOL

  START_PORT=$(( END_PORT + 1 ))
done

# Dockerfile
cat > output/Dockerfile <<'EOL'
FROM ubuntu:22.04

RUN apt-get update && \
    apt-get install -y squid apache2-utils && \
    apt-get clean

COPY squid.conf /etc/squid/squid.conf
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
EOL

# entrypoint.sh
cat > output/entrypoint.sh <<'EOL'
#!/bin/bash
set -e

htpasswd -cb /etc/squid/passwd "$SQUID_USER" "$SQUID_PASSWORD"
chown proxy:proxy /etc/squid/passwd

# เตรียม cache ให้รองรับ overlayFS (สำหรับ VPS)
mkdir -p /var/spool/squid
chown -R proxy:proxy /var/spool/squid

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

squid -z
rm -f /run/squid.pid
exec squid -N -d 1
EOL

chmod +x output/entrypoint.sh

# squid.conf template
echo "# squid.conf template" > output/squid.conf

echo "สร้างไฟล์ทั้งหมดเรียบร้อยในโฟลเดอร์ output"
