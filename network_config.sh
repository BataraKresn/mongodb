#!/bin/bash

# Network Configuration Script
# Configure access for external networks (Public IP, Tailscale, etc.)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

# Function to get current IP addresses
get_network_info() {
    print_status "=== Network Information ==="
    
    # Get public IP
    print_info "Getting network interface information..."
    echo ""
    
    # Local IP addresses
    echo "Local IP Addresses:"
    ip addr show | grep -E "inet " | grep -v "127.0.0.1" | awk '{print "  " $2}' | cut -d'/' -f1
    echo ""
    
    # Public IP (if available)
    echo "Public IP Address:"
    public_ip=$(curl -s --connect-timeout 5 ifconfig.me 2>/dev/null || echo "Not available or no internet connection")
    echo "  $public_ip"
    echo ""
    
    # Tailscale IP (if available)
    echo "Tailscale IP Address:"
    if command -v tailscale >/dev/null 2>&1; then
        tailscale_ip=$(tailscale ip 2>/dev/null || echo "Tailscale not running or configured")
        echo "  $tailscale_ip"
    else
        echo "  Tailscale not installed"
    fi
    echo ""
}

# Function to configure firewall for external access
configure_firewall() {
    print_status "Configuring firewall for external access..."
    
    # Check if ufw is available
    if command -v ufw >/dev/null 2>&1; then
        print_info "Configuring UFW firewall rules..."
        
        # MongoDB ports through HAProxy
        sudo ufw allow 27026/tcp comment "MongoDB Write (HAProxy)"
        sudo ufw allow 27027/tcp comment "MongoDB Read (HAProxy)"
        
        # HAProxy stats (be careful with this one)
        read -p "Allow HAProxy stats (port 8405) from external? This contains sensitive info. (y/N): " allow_stats
        if [[ "$allow_stats" =~ ^[Yy]$ ]]; then
            sudo ufw allow 8405/tcp comment "HAProxy Stats"
            print_warning "HAProxy stats is now accessible externally. Consider IP restrictions!"
        else
            print_info "HAProxy stats access kept local only"
        fi
        
        print_status "UFW rules configured"
    else
        print_warning "UFW not found. Please configure your firewall manually:"
        print_info "  - Allow port 27026 (MongoDB Write)"
        print_info "  - Allow port 27027 (MongoDB Read)"
        print_info "  - Optionally allow port 8405 (HAProxy Stats - be careful!)"
    fi
}

# Function to create restricted HAProxy stats config
create_secure_stats_config() {
    print_status "Creating secure HAProxy stats configuration..."
    
    # Backup original config
    cp "$SCRIPT_DIR/haproxy.cfg" "$SCRIPT_DIR/haproxy.cfg.backup"
    
    # Create restricted stats config
    cat >> "$SCRIPT_DIR/haproxy_external.cfg" << 'EOF'
# Restricted HAProxy stats for external access
listen stats_restricted
    bind *:8406
    mode http
    stats enable
    stats uri /haproxy_stats
    stats refresh 10s
    stats realm HAProxy\ Statistics\ (Read-Only)
    stats auth gotham-admin:TiB590RgNqNe
    stats admin if FALSE  # Read-only access
    
    # IP whitelist (uncomment and modify as needed)
    # acl allowed_ips src 192.168.1.0/24 10.0.0.0/8
    # http-request deny unless allowed_ips
    
    # Security headers
    http-response set-header X-Content-Type-Options nosniff
    http-response set-header X-Frame-Options DENY
    http-response set-header X-XSS-Protection "1; mode=block"
    http-response set-header Strict-Transport-Security "max-age=31536000; includeSubDomains"
EOF
    
    print_info "Created haproxy_external.cfg with restricted stats on port 8406"
    print_warning "Edit the file to add IP whitelisting for better security"
}

# Function to show connection examples
show_connection_examples() {
    source "$SCRIPT_DIR/.env"
    
    # Get server IP
    local_ip=$(ip route get 8.8.8.8 | awk '{print $7; exit}')
    
    print_status "=== Connection Examples ==="
    echo ""
    
    print_info "1. Local Access (same server):"
    echo "   Write: mongodb://gotham-admin:20czy2X81JZx@localhost:27026/admin"
    echo "   Read:  mongodb://gotham-admin:20czy2X81JZx@localhost:27027/admin"
    echo "   Stats: http://gotham-admin:TiB590RgNqNe@localhost:8405/haproxy_stats"
    echo ""
    
    print_info "2. Local Network Access:"
    echo "   Write: mongodb://gotham-admin:20czy2X81JZx@$local_ip:27026/admin"
    echo "   Read:  mongodb://gotham-admin:20czy2X81JZx@$local_ip:27027/admin"
    echo "   Stats: http://gotham-admin:TiB590RgNqNe@$local_ip:8405/haproxy_stats"
    echo ""
    
    print_info "3. Public IP Access (if available):"
    public_ip=$(curl -s --connect-timeout 3 ifconfig.me 2>/dev/null || echo "YOUR_PUBLIC_IP")
    echo "   Write: mongodb://gotham-admin:20czy2X81JZx@$public_ip:27026/admin"
    echo "   Read:  mongodb://gotham-admin:20czy2X81JZx@$public_ip:27027/admin"
    echo "   Stats: http://gotham-admin:TiB590RgNqNe@$public_ip:8405/haproxy_stats"
    echo ""
    
    print_info "4. Tailscale Access (if configured):"
    if command -v tailscale >/dev/null 2>&1; then
        tailscale_ip=$(tailscale ip 2>/dev/null || echo "YOUR_TAILSCALE_IP")
    else
        tailscale_ip="YOUR_TAILSCALE_IP"
    fi
    echo "   Write: mongodb://gotham-admin:20czy2X81JZx@$tailscale_ip:27026/admin"
    echo "   Read:  mongodb://gotham-admin:20czy2X81JZx@$tailscale_ip:27027/admin"
    echo "   Stats: http://gotham-admin:TiB590RgNqNe@$tailscale_ip:8405/haproxy_stats"
    echo ""
    
    print_warning "Security Recommendations:"
    echo "  1. Use strong passwords (already configured)"
    echo "  2. Configure firewall rules appropriately"
    echo "  3. Consider VPN (Tailscale) for external access"
    echo "  4. Monitor access logs regularly"
    echo "  5. Use SSL/TLS in production (requires certificate setup)"
}

# Function to test external connectivity
test_external_connectivity() {
    print_status "Testing external connectivity..."
    
    local_ip=$(ip route get 8.8.8.8 | awk '{print $7; exit}')
    
    # Test HAProxy stats
    print_info "Testing HAProxy stats accessibility..."
    if curl -s --connect-timeout 5 "http://gotham-admin:TiB590RgNqNe@$local_ip:8405/haproxy_stats" | grep -q "HAProxy"; then
        print_status "✓ HAProxy stats accessible from local network"
    else
        print_warning "✗ HAProxy stats not accessible (may need firewall config)"
    fi
    
    # Test MongoDB connectivity (basic port check)
    print_info "Testing MongoDB port accessibility..."
    if nc -z "$local_ip" 27026 2>/dev/null; then
        print_status "✓ MongoDB write port (27026) accessible"
    else
        print_warning "✗ MongoDB write port not accessible (may need firewall config)"
    fi
    
    if nc -z "$local_ip" 27027 2>/dev/null; then
        print_status "✓ MongoDB read port (27027) accessible"
    else
        print_warning "✗ MongoDB read port not accessible (may need firewall config)"
    fi
}

# Main menu
case "$1" in
    "info")
        get_network_info
        show_connection_examples
        ;;
    "firewall")
        configure_firewall
        ;;
    "secure-stats")
        create_secure_stats_config
        ;;
    "test")
        test_external_connectivity
        ;;
    *)
        echo "MongoDB External Access Configuration"
        echo ""
        echo "Usage: $0 {info|firewall|secure-stats|test}"
        echo ""
        echo "Commands:"
        echo "  info         - Show network information and connection examples"
        echo "  firewall     - Configure firewall rules for external access"
        echo "  secure-stats - Create secure HAProxy stats config"
        echo "  test         - Test external connectivity"
        echo ""
        echo "Examples:"
        echo "  $0 info      # Get connection strings for all network types"
        echo "  $0 firewall  # Setup firewall rules"
        echo "  $0 test      # Test if ports are accessible externally"
        exit 1
        ;;
esac