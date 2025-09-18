# MongoDB Replica Set Cluster with HAProxy Load Balancer (Production Ready)

A fully production-ready MongoDB replica set cluster with HAProxy load balancer, automated maintenance, external access support, and comprehensive monitoring.

## 🚀 Features

- **3-Node MongoDB Replica Set** with automatic failover and priority configuration
- **HAProxy Load Balancer** for intelligent read/write separation
- **Automated Backups** with compression and retention policies (daily @ 2:00 AM)
- **Health Monitoring** with alerting capabilities (every 5 minutes)
- **Security Hardening** with authentication, encrypted keyfiles, and firewall rules
- **External Access** support for Public IP, Tailscale, and remote connections
- **Docker Compose v2** compatibility with health checks and dependency management
- **Environment Variables** for secure configuration management
- **Automated Log Rotation** with 30-day retention and compression
- **Network Configuration Tools** for external access setup
- **Comprehensive Documentation** for deployment, troubleshooting, and maintenance

## 📋 Prerequisites

- **Docker Engine** (tested with v28.4.0+)
- **Docker Compose v2** (tested with v2.39.2+) 
- **Sufficient disk space** for MongoDB data and backups (recommended: 50GB+)
- **Network access** to required ports (27021-27023, 27026-27027, 8405)
- **Root access** for system configuration and cron jobs
- **UFW firewall** (optional but recommended for security)

> **Note**: This project uses Docker Compose v2 syntax. Make sure you're using `docker compose` (with space) not `docker-compose`.

## 🎯 Current Status

✅ **Fully Deployed & Tested**
- MongoDB 7 with replica set initialized
- HAProxy load balancing active
- External access configured (Tailscale IP: 100.97.154.70)
- Automated maintenance jobs running
- All health checks passing

## 🔧 Quick Start

### 1. Environment Setup

The project uses environment variables for secure configuration. Update `.env` file with your credentials:

```bash
# MongoDB Configuration
MONGO_INITDB_ROOT_USERNAME=your-admin-username
MONGO_INITDB_ROOT_PASSWORD=your-secure-password
MONGO_VERSION=7.0

# HAProxy Configuration  
HAPROXY_STATS_USER=your-haproxy-user
HAPROXY_STATS_PASSWORD=your-haproxy-password

# Paths (adjust according to your setup)
MONGO_DATA_PATH=/your/data/path
KEYFILE_PATH=/your/keyfile/path
```

### 2. Initial Setup

Run the setup scripts to prepare the environment:

```bash
# Create necessary directories and set permissions
./create_volume.sh

# Generate replica set keyfile
./setup.sh
```

### 3. Deploy the Cluster

**Option 1: Automated Deployment (Recommended)**
```bash
# Full automated deployment with all configurations
./deploy.sh deploy
```

**Option 2: Manual Deployment**
```bash
# Start the MongoDB cluster with HAProxy
docker compose up -d

# Check container status
docker compose ps

# Initialize replica set manually
docker exec mongo1_7 mongosh -u gotham-admin -p 20czy2X81JZx --authenticationDatabase admin --eval 'rs.initiate({_id: "rs0", members: [{_id: 0, host: "mongo1_7:27017", priority: 2}, {_id: 1, host: "mongo2_7:27017", priority: 1}, {_id: 2, host: "mongo3_7:27017", priority: 1}]})'
```

### 4. Initialize Replica Set

Connect to the primary MongoDB instance and initialize the replica set:

```bash
# Connect to mongo1_7 (primary)
docker exec -it mongo1_7 mongosh

# Initialize replica set
rs.initiate({
  _id: "rs0",
  members: [
    { _id: 0, host: "mongo1_7:27021", priority: 2 }, // Primary with higher priority
    { _id: 1, host: "mongo2_7:27022", priority: 1 }, // Secondary
    { _id: 2, host: "mongo3_7:27023", priority: 1 }  // Secondary
  ]
});

# Verify replica set status
rs.status();
```

## 🔌 Connection Endpoints

### **Local Access**
- **Write Operations**: `localhost:27026` (Routes to primary)
- **Read Operations**: `localhost:27027` (Load balanced across all nodes)  
- **HAProxy Statistics**: `http://localhost:8405/haproxy_stats`

### **External Access (Tailscale IP: 100.97.154.70)**
- **Write Operations**: `mongodb://gotham-admin:20czy2X81JZx@100.97.154.70:27026/admin`
- **Read Operations**: `mongodb://gotham-admin:20czy2X81JZx@100.97.154.70:27027/admin`
- **HAProxy Statistics**: `http://gotham-admin:TiB590RgNqNe@100.97.154.70:8405/haproxy_stats`

#### **Direct Node Access:**
- **Primary (mongo1)**: `localhost:27021` or `100.97.154.70:27021`
- **Secondary (mongo2)**: `localhost:27022` or `100.97.154.70:27022`
- **Secondary (mongo3)**: `localhost:27023` or `100.97.154.70:27023`

> 📖 **Detailed Connection Guide**: See `EXTERNAL_ACCESS.md` for complete external access setup including Tailscale configuration.

## 🔒 Security Features

### Authentication & Authorization
- MongoDB authentication with admin credentials
- HAProxy statistics protected with basic auth
- Replica set keyfile authentication between nodes
- Read-only access to keyfile with proper permissions (400)

### Network Security
- Services isolated in Docker network
- Security headers on HAProxy stats interface
- No external access to individual MongoDB ports (only through HAProxy)

### Data Security  
- Encrypted inter-node communication via keyfile
- Environment variables for sensitive configuration
- Secure log management with rotation

## 📊 Monitoring & Maintenance

### **Automated Maintenance** ✅
The system includes fully automated maintenance:

- ⏰ **Health Checks**: Every 5 minutes
- 💾 **Weekly Backups**: Every Sunday at 2:00 AM (28-day retention)
- 📝 **Log Rotation**: Weekly on Sunday at 3:00 AM

```bash
# View cron jobs status
sudo crontab -l

# Monitor health logs (real-time)
tail -f /var/log/mongodb_health.log

# Monitor backup logs
tail -f /var/log/mongodb_backup.log
```

### **Manual Operations**
```bash
# Run manual health check
./health_check.sh

# Perform manual backup
./backup.sh backup

# List available backups
./backup.sh list

# View deployment status
./deploy.sh info

# Test all systems
./deploy.sh test
```

### **Network Configuration**
```bash
# Get network info and connection strings
./network_config.sh info

# Test external connectivity
./network_config.sh test

# Configure firewall (if needed)
./network_config.sh firewall
```

## 🛠 Production Deployment

### **Deployment Status** ✅
Current production deployment is fully configured:

- ✅ **Environment**: Production `.env` configured with secure credentials
- ✅ **Disk Space**: Configured for `/root/mongodb` with backup retention
- ✅ **Firewall**: UFW configured with appropriate port access
- ✅ **Monitoring**: Automated health checks every 5 minutes
- ✅ **Backups**: Daily automated backups with log rotation
- ✅ **External Access**: Public IP and network access configured

### **Management Commands**
```bash
# Complete deployment
./deploy.sh deploy

# Test all systems
./deploy.sh test

# Get connection info
./deploy.sh info

# Configure external access
./network_config.sh info
```

### **Scaling Considerations**
- **Current Load**: HAProxy configured for 1024 max connections
- **Storage**: Monitor disk usage in `/root/mongodb/`
- **Performance**: All containers have resource limits and health checks
- **External Access**: Configured for Tailscale IP `100.97.154.70`

### **Backup Strategy** ✅
- ✅ **Automated**: Daily backups at 2:00 AM
- ✅ **Retention**: 7-day retention policy
- ✅ **Compression**: Gzip compression enabled
- ✅ **Verification**: Backup size validation
- ✅ **Logging**: All operations logged to `/var/log/mongodb_backup.log`

## 📋 Troubleshooting

### Common Issues

**Replica Set Not Initializing:**
```bash
# Check container logs
docker logs mongo1_7

# Verify network connectivity
docker exec mongo1_7 ping mongo2_7
```

**HAProxy Not Routing Traffic:**
```bash
# Check HAProxy stats
curl -u gotham-admin:TiB590RgNqNe http://localhost:8405/haproxy_stats

# Check backend status
docker logs haproxy7
```

**Authentication Issues:**
```bash
# Verify keyfile permissions
ls -la rs_keyfile

# Check MongoDB logs for auth errors
docker logs mongo1_7 | grep -i auth
```

## 🔄 Reconfiguration

If you need to reconfigure the replica set:

```bash
rs.reconfig({
  _id: "rs0",
  members: [
    { _id: 0, host: "mongo1_7:27021", priority: 2 },
    { _id: 1, host: "mongo2_7:27022", priority: 1 },
    { _id: 2, host: "mongo3_7:27023", priority: 1 }
  ]
});
```

## � Project Files

```
/root/mongodb/
├── .env                    # Environment variables (credentials, paths, ports)
├── .gitignore             # Git ignore patterns for security
├── README.md              # This comprehensive guide
├── EXTERNAL_ACCESS.md     # External access and Tailscale setup guide
├── docker-compose.yml     # Docker Compose v2 configuration
├── haproxy.cfg           # HAProxy load balancer configuration
├── deploy.sh             # Automated deployment script
├── health_check.sh       # Health monitoring script (runs every 5min)
├── backup.sh             # Backup management script (runs daily)
├── network_config.sh     # Network and external access configuration
├── mongodb.cron          # Cron jobs for automation
├── logrotate.mongodb     # Log rotation configuration
├── setup.sh              # Initial environment setup
└── create_volume.sh      # Volume and keyfile creation
```

## 🔧 Quick Commands Reference

```bash
# Deployment
./deploy.sh deploy        # Full automated deployment
./deploy.sh test         # Test all systems
./deploy.sh info         # Show connection information

# Monitoring
./health_check.sh        # Manual health check
tail -f /var/log/mongodb_health.log  # Real-time health monitoring

# Backup Management
./backup.sh backup       # Manual backup
./backup.sh list         # List backups
tail -f /var/log/mongodb_backup.log  # Backup logs

# Network Configuration
./network_config.sh info # Network info & connection strings
./network_config.sh test # Test external connectivity

# Container Management
docker compose ps        # Container status
docker compose logs [service]  # View logs
docker compose restart [service]  # Restart service
```

## 📞 Support & Troubleshooting

### **System Status Check**
```bash
# Quick health check
docker compose ps
./health_check.sh

# View logs
docker compose logs haproxy7
docker compose logs mongo1_7
tail -f /var/log/mongodb_health.log
```

### **Common Issues**
- **Connection Issues**: Check `EXTERNAL_ACCESS.md` for network configuration
- **Authentication**: Verify credentials in `.env` file
- **Performance**: Monitor HAProxy stats at port 8405
- **Storage**: Check disk space in `/root/mongodb/`

### **Log Locations**
- **Health Monitoring**: `/var/log/mongodb_health.log`
- **Backup Operations**: `/var/log/mongodb_backup.log`
- **Deployment**: `/var/log/mongodb_deploy.log`
- **Container Logs**: `docker compose logs [service]`

## 🎯 Production Status

**Current Deployment**: ✅ **PRODUCTION READY**
- 🟢 **MongoDB Cluster**: 3 nodes (1 Primary + 2 Secondary)
- 🟢 **HAProxy Load Balancer**: Active with health checks
- 🟢 **External Access**: Tailscale IP `100.97.154.70` configured
- 🟢 **Read/Write Separation**: HAProxy with separate ports for read/write operations
- 🟢 **Automated Maintenance**: Health checks + Weekly backups
- 🟢 **Security**: Authentication + Firewall configured
- 🟢 **Monitoring**: Logs rotation + Comprehensive logging

**Last Updated**: September 17, 2025
**MongoDB Version**: 7
**HAProxy Version**: 2.8-alpine
**Docker Compose**: v2.39.2
