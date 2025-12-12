import sys
import os
from PyQt5.QtWidgets import (
    QApplication, QWidget, QLabel, QLineEdit, QPushButton, QVBoxLayout,
    QHBoxLayout, QTextEdit, QCheckBox
)
from PyQt5.QtCore import Qt

class DockerComposeGenerator(QWidget):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("Docker-compose Generator")
        self.resize(500, 400)
        self.init_ui()

    def init_ui(self):
        layout = QVBoxLayout()

        # จำนวน Proxy
        h_layout_proxies = QHBoxLayout()
        h_layout_proxies.addWidget(QLabel("จำนวน Proxy (หลัก 100):"))
        self.entry_proxies = QLineEdit()
        self.entry_proxies.setPlaceholderText("เช่น 100, 200, 500")
        h_layout_proxies.addWidget(self.entry_proxies)
        layout.addLayout(h_layout_proxies)

        # SQUID_USER
        h_layout_user = QHBoxLayout()
        h_layout_user.addWidget(QLabel("SQUID_USER:"))
        self.entry_user = QLineEdit("phanurat")
        h_layout_user.addWidget(self.entry_user)
        layout.addLayout(h_layout_user)

        # SQUID_PASSWORD
        h_layout_password = QHBoxLayout()
        h_layout_password.addWidget(QLabel("SQUID_PASSWORD:"))
        self.entry_password = QLineEdit("1234")
        self.entry_password.setEchoMode(QLineEdit.Password)
        h_layout_password.addWidget(self.entry_password)
        layout.addLayout(h_layout_password)

        # Checkbox สำหรับสร้าง squid.conf template
        self.chk_squid_conf = QCheckBox("สร้าง squid.conf template ด้วย")
        self.chk_squid_conf.setChecked(True)
        layout.addWidget(self.chk_squid_conf)

        # ปุ่มสร้างไฟล์
        self.btn_generate = QPushButton("สร้างไฟล์ทั้งหมด")
        self.btn_generate.clicked.connect(self.generate_files)
        layout.addWidget(self.btn_generate)

        # ปุ่มล้างฟอร์ม
        self.btn_clear = QPushButton("ล้างฟอร์ม")
        self.btn_clear.clicked.connect(self.clear_form)
        layout.addWidget(self.btn_clear)

        # QTextEdit สำหรับแสดง log
        self.txt_log = QTextEdit()
        self.txt_log.setReadOnly(True)
        self.txt_log.setStyleSheet("background-color: #f0f0f0;")
        layout.addWidget(self.txt_log)

        self.setLayout(layout)

    def log(self, message):
        """ฟังก์ชันเพิ่มข้อความลง QTextEdit"""
        self.txt_log.append(message)
        self.txt_log.verticalScrollBar().setValue(self.txt_log.verticalScrollBar().maximum())

    def clear_form(self):
        self.entry_proxies.clear()
        self.entry_user.setText("phanurat")
        self.entry_password.setText("1234")
        self.chk_squid_conf.setChecked(True)
        self.txt_log.clear()

    def generate_files(self):
        try:
            total_proxies = int(self.entry_proxies.text())
            if total_proxies % 100 != 0 or total_proxies <= 0:
                self.log("❌ Error: จำนวน proxy ต้องเป็นจำนวนหลัก 100 และมากกว่า 0")
                return

            instances = total_proxies // 100
            start_port = 15000
            user = self.entry_user.text()
            password = self.entry_password.text()

            os.makedirs("output", exist_ok=True)
            self.log(f"📁 สร้างโฟลเดอร์ output...")

            # สร้าง docker-compose.yml
            compose_path = "output/docker-compose.yml"
            with open(compose_path, "w", encoding="utf-8") as f:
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

                    self.log(f"✅ สร้าง instance{i}.env (Port {start_port}-{end_port-1})")
                    start_port = end_port

            # Dockerfile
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
            self.log("✅ สร้าง Dockerfile")

            # entrypoint.sh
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
            self.log("✅ สร้าง entrypoint.sh")

            # squid.conf template
            if self.chk_squid_conf.isChecked():
                squid_conf_content = """# squid.conf - default template

auth_param basic program /usr/lib/squid/basic_ncsa_auth /etc/squid/passwd
auth_param basic realm Proxy
auth_param basic credentialsttl 2 hours

acl authenticated proxy_auth REQUIRED

http_access allow authenticated
http_access deny all

cache_log /var/log/squid/cache.log
cache_dir ufs /var/spool/squid 100 16 256

# http_port จะถูกสร้างจาก entrypoint.sh
"""
                with open("output/squid.conf", "w", encoding="utf-8") as f:
                    f.write(squid_conf_content)
                self.log("✅ สร้าง squid.conf template")

            self.log(f"🎉 สร้างไฟล์ทั้งหมดเรียบร้อยสำหรับ {instances} instance!")

        except ValueError:
            self.log("❌ Error: กรอกข้อมูลไม่ถูกต้อง (ต้องเป็นตัวเลขหลัก 100)")

if __name__ == "__main__":
    app = QApplication(sys.argv)
    window = DockerComposeGenerator()
    window.show()
    sys.exit(app.exec_())
