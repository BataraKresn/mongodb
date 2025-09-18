#!/bin/bash

# MongoDB Health Check and Monitoring Script
# This script checks the health of MongoDB replica set and sends alerts if needed

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="/var/log/mongodb_health.log"
ALERT_EMAIL="admin@example.com"

# Load environment variables
source "${SCRIPT_DIR}/.env"

# Function to log messages
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# Function to check MongoDB connection
check_mongo_connection() {
    local host=$1
    local port=$2
    local container_name=$3
    
    log_message "Checking MongoDB connection for $container_name ($host:$port)"
    
    # Check if container is running
    if ! docker ps --filter "name=$container_name" --filter "status=running" | grep -q "$container_name"; then
        log_message "ERROR: Container $container_name is not running!"
        return 1
    fi
    
    # Check MongoDB connectivity
    if docker exec "$container_name" mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --eval "db.adminCommand('ping')" --quiet >/dev/null 2>&1; then
        log_message "SUCCESS: $container_name is responding"
        return 0
    else
        log_message "ERROR: $container_name is not responding to ping"
        return 1
    fi
}

# Function to check replica set status
check_replica_status() {
    log_message "Checking replica set status"
    
    # Connect to primary and check replica set status
    local rs_status=$(docker exec mongo1_7 mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --eval "rs.status()" --quiet 2>/dev/null)
    
    if [ $? -eq 0 ]; then
        log_message "Replica set status check successful"
        echo "$rs_status" >> "$LOG_FILE"
        return 0
    else
        log_message "ERROR: Failed to get replica set status"
        return 1
    fi
}

# Function to check HAProxy status
check_haproxy_status() {
    log_message "Checking HAProxy status"
    
    # Check if HAProxy container is running
    if ! docker ps --filter "name=haproxy7" --filter "status=running" | grep -q "haproxy7"; then
        log_message "ERROR: HAProxy container is not running!"
        return 1
    fi
    
    # Check HAProxy stats endpoint
    if curl -s --connect-timeout 5 "http://admin:${HAPROXY_STATS_PASSWORD}@localhost:${HAPROXY_STATS_PORT}/haproxy_stats" >/dev/null; then
        log_message "SUCCESS: HAProxy is responding"
        return 0
    else
        log_message "ERROR: HAProxy stats endpoint is not accessible"
        return 1
    fi
}

# Function to send alert (placeholder - implement according to your notification system)
send_alert() {
    local message=$1
    log_message "ALERT: $message"
    
    # Example: Send email alert (requires mail command or SMTP configuration)
    # echo "$message" | mail -s "MongoDB Cluster Alert" "$ALERT_EMAIL"
    
    # Example: Send to webhook or Slack
    # curl -X POST -H 'Content-type: application/json' \
    #      --data "{\"text\":\"MongoDB Alert: $message\"}" \
    #      YOUR_WEBHOOK_URL
}

# Main health check function
main_health_check() {
    log_message "Starting MongoDB cluster health check"
    
    local errors=0
    
    # Check individual MongoDB instances
    check_mongo_connection "mongo1_7" "27021" "mongo1_7" || ((errors++))
    check_mongo_connection "mongo2_7" "27022" "mongo2_7" || ((errors++))
    check_mongo_connection "mongo3_7" "27023" "mongo3_7" || ((errors++))
    
    # Check replica set status
    check_replica_status || ((errors++))
    
    # Check HAProxy
    check_haproxy_status || ((errors++))
    
    if [ $errors -eq 0 ]; then
        log_message "All health checks passed successfully"
    else
        send_alert "MongoDB cluster health check failed with $errors errors. Check logs for details."
    fi
    
    log_message "Health check completed with $errors errors"
    return $errors
}

# Run the health check
main_health_check