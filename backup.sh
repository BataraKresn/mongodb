#!/bin/bash

# MongoDB Backup Script for Production
# Performs automatic backups of MongoDB replica set with rotation

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="/root/mongodb/backups"
LOG_FILE="/var/log/mongodb_backup.log"
RETENTION_DAYS=28  # Keep 4 weeks of weekly backups

# Load environment variables
source "${SCRIPT_DIR}/.env"

# Function to log messages
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# Function to create backup directory
setup_backup_dir() {
    if [ ! -d "$BACKUP_DIR" ]; then
        log_message "Backup directory not found, creating: $BACKUP_DIR"
        if mkdir -p "$BACKUP_DIR"; then
            log_message "Successfully created backup directory: $BACKUP_DIR"
            chmod 755 "$BACKUP_DIR"
        else
            log_message "ERROR: Failed to create backup directory: $BACKUP_DIR"
            return 1
        fi
    else
        log_message "Backup directory already exists, skipping creation: $BACKUP_DIR"
    fi
    
    # Ensure directory is writable
    if [ ! -w "$BACKUP_DIR" ]; then
        log_message "ERROR: Backup directory is not writable: $BACKUP_DIR"
        return 1
    fi
    
    return 0
}

# Function to perform MongoDB dump
perform_backup() {
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local backup_path="${BACKUP_DIR}/mongodb_backup_${timestamp}"
    
    log_message "Starting MongoDB backup to: $backup_path"
    
    # Create backup using mongodump from primary node
    docker exec mongo1_7 mongodump \
        --host localhost:27017 \
        --username "$MONGO_INITDB_ROOT_USERNAME" \
        --password "$MONGO_INITDB_ROOT_PASSWORD" \
        --authenticationDatabase admin \
        --out "/data/db/backup_${timestamp}" \
        --gzip \
        --oplog
    
    if [ $? -eq 0 ]; then
        # Copy backup from container to host
        docker cp "mongo1_7:/data/db/backup_${timestamp}" "$backup_path"
        
        # Remove backup from container
        docker exec mongo1_7 rm -rf "/data/db/backup_${timestamp}"
        
        # Compress backup
        tar -czf "${backup_path}.tar.gz" -C "$BACKUP_DIR" "$(basename "$backup_path")"
        rm -rf "$backup_path"
        
        log_message "Backup completed successfully: ${backup_path}.tar.gz"
        
        # Verify backup file
        if [ -f "${backup_path}.tar.gz" ] && [ -s "${backup_path}.tar.gz" ]; then
            local size=$(du -h "${backup_path}.tar.gz" | cut -f1)
            log_message "Backup file size: $size"
            return 0
        else
            log_message "ERROR: Backup file is missing or empty"
            return 1
        fi
    else
        log_message "ERROR: MongoDB backup failed"
        return 1
    fi
}

# Function to cleanup old backups
cleanup_old_backups() {
    log_message "Cleaning up backups older than $RETENTION_DAYS days"
    
    find "$BACKUP_DIR" -name "mongodb_backup_*.tar.gz" -type f -mtime +$RETENTION_DAYS -delete
    
    local remaining=$(find "$BACKUP_DIR" -name "mongodb_backup_*.tar.gz" -type f | wc -l)
    log_message "Cleanup completed. $remaining backup files remaining"
}

# Function to verify MongoDB is accessible
verify_mongodb() {
    log_message "Verifying MongoDB connectivity before backup"
    
    if docker exec mongo1_7 mongosh --host localhost --port 27017 --eval "db.adminCommand('ping')" --quiet >/dev/null 2>&1; then
        log_message "MongoDB is accessible"
        return 0
    else
        log_message "ERROR: Cannot connect to MongoDB"
        return 1
    fi
}

# Main backup function
main_backup() {
    log_message "Starting MongoDB backup process"
    
    # Setup backup directory
    if ! setup_backup_dir; then
        log_message "Backup aborted due to directory setup failure"
        return 1
    fi
    
    # Verify MongoDB connectivity
    if ! verify_mongodb; then
        log_message "Backup aborted due to connectivity issues"
        return 1
    fi
    
    # Perform backup
    if perform_backup; then
        log_message "Backup process completed successfully"
        
        # Cleanup old backups
        cleanup_old_backups
        
        return 0
    else
        log_message "Backup process failed"
        return 1
    fi
}

# Function to list available backups
list_backups() {
    log_message "Listing available backups:"
    find "$BACKUP_DIR" -name "mongodb_backup_*.tar.gz" -type f -exec ls -lh {} \; | sort
}

# Function to restore from backup (manual operation)
restore_backup() {
    local backup_file=$1
    
    if [ -z "$backup_file" ]; then
        echo "Usage: $0 restore <backup_file>"
        list_backups
        return 1
    fi
    
    if [ ! -f "$backup_file" ]; then
        log_message "ERROR: Backup file not found: $backup_file"
        return 1
    fi
    
    log_message "WARNING: This will restore from backup: $backup_file"
    log_message "Make sure to stop the application and ensure no writes are happening"
    read -p "Are you sure you want to continue? (yes/no): " confirm
    
    if [ "$confirm" != "yes" ]; then
        log_message "Restore operation cancelled"
        return 1
    fi
    
    # Implementation would depend on your specific restore requirements
    log_message "Restore functionality - implement based on your requirements"
}

# Main script logic
case "$1" in
    "backup")
        main_backup
        ;;
    "list")
        list_backups
        ;;
    "restore")
        restore_backup "$2"
        ;;
    *)
        echo "Usage: $0 {backup|list|restore}"
        echo "  backup  - Perform backup"
        echo "  list    - List available backups"
        echo "  restore - Restore from backup (requires backup file path)"
        exit 1
        ;;
esac