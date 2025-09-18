#!/bin/bash

# Production Deployment Script for MongoDB Cluster
# This script automates the complete setup process

set -e  # Exit on any error

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="/var/log/mongodb_deploy.log"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1" | tee -a "$LOG_FILE"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$LOG_FILE"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
}

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Function to check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    # Check Docker
    if ! command_exists docker; then
        print_error "Docker is not installed or not in PATH"
        exit 1
    fi
    
    # Check Docker Compose (v2 uses 'docker compose')
    if ! docker compose version >/dev/null 2>&1; then
        print_error "Docker Compose v2 is not available"
        exit 1
    fi
    
    # Check if .env file exists
    if [ ! -f "$SCRIPT_DIR/.env" ]; then
        print_error ".env file not found. Please create it first."
        exit 1
    fi
    
    print_status "Prerequisites check passed"
}

# Function to setup directories and permissions
setup_environment() {
    print_status "Setting up environment..."
    
    # Source environment variables
    source "$SCRIPT_DIR/.env"
    
    # Create data directories
    if [ ! -d "$MONGO_DATA_PATH" ]; then
        sudo mkdir -p "$MONGO_DATA_PATH"/{mongo1_data,mongo2_data,mongo3_data,mongo1_config,mongo2_config,mongo3_config,backups}
        sudo chown -R 999:999 "$MONGO_DATA_PATH"
        sudo chmod -R 755 "$MONGO_DATA_PATH"
        print_status "Created data directories"
    else
        print_status "Data directories already exist"
    fi
    
    # Create log directories
    sudo mkdir -p /var/log
    sudo touch /var/log/mongodb_health.log /var/log/mongodb_backup.log
    sudo chmod 644 /var/log/mongodb_*.log
    
    print_status "Environment setup completed"
}

# Function to generate keyfile
generate_keyfile() {
    print_status "Generating replica set keyfile..."
    
    if [ ! -f "$SCRIPT_DIR/rs_keyfile" ]; then
        openssl rand -base64 756 > "$SCRIPT_DIR/rs_keyfile"
        chmod 0400 "$SCRIPT_DIR/rs_keyfile"
        chown 999:999 "$SCRIPT_DIR/rs_keyfile"
        print_status "Keyfile generated successfully"
    else
        print_status "Keyfile already exists"
    fi
}

# Function to create Docker network
create_network() {
    print_status "Creating Docker network..."
    
    if ! docker network ls | grep -q "mongo-cluster"; then
        docker network create mongo-cluster
        print_status "Docker network 'mongo-cluster' created"
    else
        print_status "Docker network 'mongo-cluster' already exists"
    fi
}

# Function to deploy services
deploy_services() {
    print_status "Deploying MongoDB cluster..."
    
    # Start services
    docker compose up -d
    
    # Wait for services to be ready
    print_status "Waiting for services to start..."
    sleep 30
    
    # Check service status
    if docker compose ps | grep -q "Up"; then
        print_status "Services started successfully"
    else
        print_error "Some services failed to start"
        docker compose ps
        exit 1
    fi
}

# Function to initialize replica set
initialize_replica_set() {
    print_status "Initializing MongoDB replica set..."
    
    # Wait for MongoDB to be ready
    local max_attempts=30
    local attempt=1
    
    while [ $attempt -le $max_attempts ]; do
        if docker exec mongo1_7 mongosh --eval "db.adminCommand('ping')" --quiet >/dev/null 2>&1; then
            break
        fi
        print_status "Waiting for MongoDB to be ready (attempt $attempt/$max_attempts)..."
        sleep 10
        ((attempt++))
    done
    
    if [ $attempt -gt $max_attempts ]; then
        print_error "MongoDB failed to start within expected time"
        exit 1
    fi
    
    # Initialize replica set
    docker exec mongo1_7 mongosh --eval '
        rs.initiate({
            _id: "rs0",
            members: [
                { _id: 0, host: "mongo1_7:27021", priority: 2 },
                { _id: 1, host: "mongo2_7:27022", priority: 1 },
                { _id: 2, host: "mongo3_7:27023", priority: 1 }
            ]
        });
    ' --quiet
    
    # Wait for replica set to be ready
    sleep 20
    
    # Verify replica set status
    if docker exec mongo1_7 mongosh --eval "rs.status()" --quiet | grep -q "PRIMARY"; then
        print_status "Replica set initialized successfully"
    else
        print_warning "Replica set initialization may need more time"
    fi
}

# Function to setup monitoring and backups
setup_monitoring() {
    print_status "Setting up monitoring and backup automation..."
    
    # Make scripts executable
    chmod +x "$SCRIPT_DIR/health_check.sh"
    chmod +x "$SCRIPT_DIR/backup.sh"
    
    # Setup logrotate
    if [ -f "$SCRIPT_DIR/logrotate.mongodb" ]; then
        sudo cp "$SCRIPT_DIR/logrotate.mongodb" /etc/logrotate.d/mongodb
        print_status "Log rotation configured"
    fi
    
    print_status "Monitoring setup completed"
    print_warning "Remember to install cron jobs manually: sudo crontab mongodb.cron"
}

# Function to run post-deployment tests
run_tests() {
    print_status "Running post-deployment tests..."
    
    # Test MongoDB connectivity
    source "$SCRIPT_DIR/.env"
    if docker exec mongo1_7 mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --eval "db.adminCommand('ping')" --quiet >/dev/null 2>&1; then
        print_status "✓ MongoDB connectivity test passed"
    else
        print_error "✗ MongoDB connectivity test failed"
    fi
    
    # Test HAProxy
    local haproxy_port=$(grep HAPROXY_STATS_PORT "$SCRIPT_DIR/.env" | cut -d'=' -f2)
    if curl -s --connect-timeout 5 "http://localhost:$haproxy_port/haproxy_stats" >/dev/null; then
        print_status "✓ HAProxy accessibility test passed"
    else
        print_error "✗ HAProxy accessibility test failed"
    fi
    
    # Test replica set
    if docker exec mongo1_7 mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --eval "rs.status()" --quiet | grep -q "members"; then
        print_status "✓ Replica set test passed"
    else
        print_error "✗ Replica set test failed"
    fi
}

# Function to display connection information
display_info() {
    source "$SCRIPT_DIR/.env"
    
    echo ""
    print_status "=== DEPLOYMENT COMPLETED ==="
    echo ""
    echo "Connection Information:"
    echo "  Write Operations:  localhost:$HAPROXY_WRITE_PORT"
    echo "  Read Operations:   localhost:$HAPROXY_READ_PORT"
    echo "  HAProxy Stats:     http://localhost:$HAPROXY_STATS_PORT/haproxy_stats"
    echo "                     Username: $HAPROXY_STATS_USER"
    echo ""
    echo "Direct MongoDB Access:"
    echo "  Primary (mongo1):  localhost:$MONGO1_PORT"
    echo "  Secondary (mongo2): localhost:$MONGO2_PORT"
    echo "  Secondary (mongo3): localhost:$MONGO3_PORT"
    echo ""
    echo "Management Commands:"
    echo "  Health Check:      ./health_check.sh"
    echo "  Backup:            ./backup.sh backup"
    echo "  View Logs:         docker compose logs [service]"
    echo ""
    print_warning "Don't forget to:"
    print_warning "1. Install cron jobs: sudo crontab mongodb.cron"
    print_warning "2. Configure firewall rules for production"
    print_warning "3. Set up external monitoring alerts"
    echo ""
}

# Main deployment function
main() {
    print_status "Starting MongoDB cluster deployment..."
    
    check_prerequisites
    setup_environment
    generate_keyfile
    create_network
    deploy_services
    initialize_replica_set
    setup_monitoring
    run_tests
    display_info
    
    print_status "Deployment completed successfully!"
}

# Script entry point
case "$1" in
    "deploy")
        main
        ;;
    "test")
        run_tests
        ;;
    "info")
        display_info
        ;;
    *)
        echo "Usage: $0 {deploy|test|info}"
        echo "  deploy - Full deployment process"
        echo "  test   - Run post-deployment tests"
        echo "  info   - Display connection information"
        exit 1
        ;;
esac