import os
import sys

def generate_files(total_proxies, user, password):
    if total_proxies % 100 != 0 or total_proxies <= 0:
        print("Error: จำนวน proxy ต้องเป็นจำนวนหลัก 100 และมากกว่า 0")
        sys.exit(1)

    instances = total_proxies // 100
    start_port = 15000

    # สร้างโฟลเดอร์ output
    os.makedirs("output", exist_ok=True)

    # สร้าง docker-compose.yml
    with open("output/docker-compose.yml", "w", encoding="utf-8") as f:
        f.write("version: '3'\n\nservices:\n")
        for i in range(1, instances+1):
            end_port = start_port + 100
            f.write(f"  squid{i}:\n")
            f.write("    build: .\n")
            f.write(f"    container_name: squid{i}\n")
            f.write(f"    env_file: instance{i}.env\n")
            f.write(f"    ports:\n")
            f.write(f"      - \"{start_port}-{end_port-1}:{start_port}-{end_port-1}\"\n\n")

            # สร้างไฟล์ .env
            with open(f"output/instance{i}.env", "w", encoding="utf-8") as env_file:
                env_file.write(f"SQUID_USER={user}\n")
                env_file.write(f"SQUID_PASSWORD={password}\n")
                env_file.write(f"START_PORT={start_port}\n")
                env_file.write(f"END_PORT={end_port-1}\n")

            start_port = end_port

    # สร้าง Dockerfile
    dockerfile_content = f"""FROM ubuntu:22.04

RUN apt-get update && \\
    apt-get install -y squid apache2-utils && \\
    apt-get clean

COPY squid.conf /etc/squid/squid.conf
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 15000-{15000+total_proxies-1}

ENTRYPOINT ["/entrypoint.sh"]
"""
    with open("output/Dockerfile", "w", encoding="utf-8") as f:
        f.write(dockerfile_content)

    # สร้าง entrypoint.sh
    entrypoint_content = """#!/bin/bash
set -e

htpasswd -cb /etc/squid/passwd "$SQUID_USER" "$SQUID_PASSWORD"
chown proxy:proxy /etc/squid/passwd

rm -f /etc/squid/squid.conf
touch /etc/squid/squid.conf

for PORT in $(seq $START_PORT $END_PORT); do
    echo "http_port 0.0.0.0:$PORT" >> /etc/squid/squid.conf
done

cat >> /etc/squid/squid.conf <<EOL
auth_param basic program /usr/lib/squid/basic_ncsa_auth /etc/squid/passwd
auth_param basic realm Proxy
auth_param basic credentialsttl 2 hours

acl authenticated proxy_auth REQUIRED
http_access allow authenticated
http_access deny all

cache_log /var/log/squid/cache.log
cache_dir ufs /var/spool/squid 100 16 256
EOL

squid -z
rm -f /run/squid.pid
exec squid -N -d 1
"""
    with open("output/entrypoint.sh", "w", encoding="utf-8") as f:
        f.write(entrypoint_content)
    os.chmod("output/entrypoint.sh", 0o755)

    # สร้าง squid.conf template
    squid_conf_content = """# squid.conf - default template

# Basic Authentication
auth_param basic program /usr/lib/squid/basic_ncsa_auth /etc/squid/passwd
auth_param basic realm Proxy
auth_param basic credentialsttl 2 hours

# ACL สำหรับผู้ใช้ที่ authenticated
acl authenticated proxy_auth REQUIRED

# อนุญาตเฉพาะผู้ใช้ที่ authenticated
http_access allow authenticated

# ปฏิเสธทุกคนอื่น
http_access deny all

# Log & Cache
cache_log /var/log/squid/cache.log
cache_dir ufs /var/spool/squid 100 16 256

# หมายเหตุ: http_port จะถูกสร้างจาก entrypoint.sh
"""
    with open("output/squid.conf", "w", encoding="utf-8") as f:
        f.write(squid_conf_content)

    print(f"สร้าง {instances} instance และไฟล์ทั้งหมดเรียบร้อยในโฟลเดอร์ output")

def main():
    if len(sys.argv) < 4:
        print("Usage: python generate.py <จำนวน_proxy> <SQUID_USER> <SQUID_PASSWORD>")
        print("ตัวอย่าง: python generate.py 1500 phanurat 1111")
        sys.exit(1)

    total_proxies = int(sys.argv[1])
    user = sys.argv[2]
    password = sys.argv[3]

    generate_files(total_proxies, user, password)

if __name__ == "__main__":
    main()
