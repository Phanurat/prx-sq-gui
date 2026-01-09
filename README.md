# 🐋 Docker-Squid Generator

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)  
สคริปต์สำหรับสร้าง **docker-compose.yml** และไฟล์ที่เกี่ยวข้องสำหรับสร้าง **Squid Proxy Instances** อัตโนมัติ

---

## 🔹 คุณสมบัติ

- สร้าง **docker-compose.yml** พร้อม container สำหรับทุก instance  
- สร้าง **Dockerfile**, **entrypoint.sh**, **squid.conf**, และ **instanceX.env** อัตโนมัติ  
- กำหนด **จำนวน proxy**, **user**, และ **password** ง่าย ๆ  
- รองรับ **Windows, Linux, macOS**  
- Ports เริ่มต้นจาก `15000` และต่อเนื่องตามจำนวน proxy

---

## 📁 โครงสร้างไฟล์หลังสร้าง
```sh
output/
├─ docker-compose.yml
├─ Dockerfile
├─ entrypoint.sh
├─ squid.conf
├─ instance1.env
├─ instance2.env
└─ … (ตามจำนวน instance)
```


---

## ⚙️ การใช้งาน

### 1️⃣ Linux / macOS (Shell Script)

```bash
chmod +x generate.sh
./generate.sh <value_proxy> <SQUID_USER> <SQUID_PASSWORD>

```
### Generate
```bash
./generate.sh 1500 exampleUser xamplePassword
```

## OR ALL IPv6
```bash
chmod +x generate-all-ipv6.sh
./generate-all-ipv6.sh <value_proxy> <SQUID_USER> <SQUID_PASSWORD>
```

### Deploy Docker

```bash
cd output
docker-compose up -d

```

### Test Proxy with PC

## ip pc
```bash
curl http://ipinfo.io/ip
```

## test with proxy

```bash 
curl -x http://user:password@IPv4:port (http://ipinfo.io/ip)
```
