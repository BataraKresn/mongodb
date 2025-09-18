# MongoDB External Access Guide

## 🌐 Akses dari Luar Jaringan

Konfigurasi MongoDB cluster Anda sudah mendukung akses eksternal melalui:

### 📡 **Public IP Access**
Server IP: `100.97.154.70` (Tailscale)

**Connection Strings:**
```bash
# Write Operations (ke Primary)
mongodb://gotham-admin:20czy2X81JZx@100.97.154.70:27026/admin

# Read Operations (Load balanced)  
mongodb://gotham-admin:20czy2X81JZx@100.97.154.70:27027/admin

# HAProxy Stats
http://gotham-admin:TiB590RgNqNe@100.97.154.70:8405/haproxy_stats
```

### 🔧 **Connection Examples**

**MongoDB Compass:**
```
Connection String: mongodb://gotham-admin:20czy2X81JZx@100.97.154.70:27026/admin
```

**Node.js Application:**
```javascript
const { MongoClient } = require('mongodb');

// Write operations
const writeClient = new MongoClient('mongodb://gotham-admin:20czy2X81JZx@100.97.154.70:27026/admin');

// Read operations  
const readClient = new MongoClient('mongodb://gotham-admin:20czy2X81JZx@100.97.154.70:27027/admin');
```

**Python Application:**
```python
from pymongo import MongoClient

# Write operations
write_client = MongoClient('mongodb://gotham-admin:20czy2X81JZx@100.97.154.70:27026/admin')

# Read operations
read_client = MongoClient('mongodb://gotham-admin:20czy2X81JZx@100.97.154.70:27027/admin')
```

## 🛡️ **Tailscale Setup (Recommended for Security)**

Tailscale memberikan akses aman ke server Anda melalui VPN mesh network.

### **Install Tailscale on Server:**
```bash
# Install Tailscale
curl -fsSL https://tailscale.com/install.sh | sh

# Start Tailscale
sudo tailscale up

# Get Tailscale IP
tailscale ip -4
```

### **Install Tailscale on Client:**
1. Download dari https://tailscale.com/download
2. Login dengan akun yang sama
3. Connect ke jaringan

### **Connection via Tailscale:**
```bash
# Setelah mendapat Tailscale IP (misal: 100.64.0.1)
mongodb://gotham-admin:20czy2X81JZx@100.64.0.1:27026/admin
```

## 🔒 **Security Best Practices**

### **1. Firewall Configuration** ✅
```bash
# Current firewall status (sudah dikonfigurasi):
- Port 27026 (MongoDB Write) - ALLOWED
- Port 27027 (MongoDB Read) - ALLOWED  
- Port 8405 (HAProxy Stats) - ALLOWED
```

### **2. IP Whitelisting (Optional)**
Edit `/root/mongodb/haproxy.cfg` untuk membatasi akses:
```
# Tambahkan di section stats:
acl allowed_ips src 192.168.1.0/24 10.0.0.0/8 YOUR_CLIENT_IP
http-request deny unless allowed_ips
```

### **3. SSL/TLS Setup (Production)**
Untuk production, setup SSL certificate:
```bash
# Install Let's Encrypt
sudo apt install certbot

# Generate certificate
sudo certbot certonly --standalone -d your-domain.com

# Update HAProxy config untuk SSL
```

## 🧪 **Testing External Access**

### **Test dari Client:**
```bash
# Test port connectivity
nc -zv 100.97.154.70 27026
nc -zv 100.97.154.70 27027

# Test MongoDB connection
mongosh mongodb://gotham-admin:20czy2X81JZx@100.97.154.70:27026/admin --eval "db.adminCommand('ping')"

# Test HAProxy Stats
curl -u gotham-admin:TiB590RgNqNe http://100.97.154.70:8405/haproxy_stats
```

### **Test dari Server:**
```bash
# Test external connectivity  
./network_config.sh test

# Monitor connections
docker compose logs -f haproxy7
```

## 🔍 **Monitoring & Troubleshooting**

### **Check Connection Status:**
```bash
# View active connections
docker exec haproxy7 echo "show stat" | socat stdio /var/run/haproxy.sock

# Monitor logs
docker compose logs -f

# Check MongoDB status
docker exec mongo1_7 mongosh -u gotham-admin -p 20czy2X81JZx --authenticationDatabase admin --eval "rs.status()"
```

### **Common Issues:**

**1. Connection Refused:**
- Check firewall: `sudo ufw status`
- Check containers: `docker compose ps`
- Check ports: `netstat -tlnp | grep :27026`

**2. Authentication Failed:**
- Verify credentials in `.env`
- Check MongoDB logs: `docker logs mongo1_7`

**3. HAProxy Not Routing:**
- Check backend status in stats interface
- Verify MongoDB health: `./health_check.sh`

## 📱 **Mobile/Remote Access**

### **Android/iOS MongoDB Clients:**
- **MongoDB Compass Mobile** (jika tersedia)
- **Database clients** dengan MongoDB support
- **Web applications** yang connect ke cluster

### **Web Dashboard:**
Anda bisa membuat web dashboard sederhana yang connect ke MongoDB cluster untuk monitoring dari browser.

---

**✅ Setup Completed Successfully!**

Server MongoDB cluster Anda sekarang dapat diakses dari:
- ✅ Tailscale IP: `100.97.154.70`
- ✅ Local network
- ✅ HAProxy Load Balancing aktif
- ✅ Security configured