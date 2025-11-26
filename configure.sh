#!/bin/bash

set -e

GOOGLE_DNS1="8.8.8.8"
GOOGLE_DNS2="8.8.4.4"
CLOUDFLARE_DNS1="1.1.1.1"
CLOUDFLARE_DNS2="1.0.0.1"
INTERFACE="Wi-Fi"

get_router_ip() {
    local gateway=$(route -n get default 2>/dev/null | grep gateway | awk '{print $2}')
    if [ -z "$gateway" ]; then
        gateway=$(netstat -rn | grep default | awk '{print $2}' | head -1)
    fi
    echo "$gateway"
}

backup_current_dns() {
    local backup_file="$HOME/.dns_backup_$(date +%Y%m%d_%H%M%S).txt"
    networksetup -getdnsservers "$INTERFACE" > "$backup_file" 2>/dev/null || echo "" > "$backup_file"
    echo "$backup_file"
}

restore_dns() {
    local backup_file=$1
    if [ -f "$backup_file" ]; then
        local dns_servers=$(cat "$backup_file")
        if [ -z "$dns_servers" ] || [ "$dns_servers" = "There aren't any DNS Servers set on Wi-Fi." ]; then
            networksetup -setdnsservers "$INTERFACE" "Empty"
        else
            networksetup -setdnsservers "$INTERFACE" $(cat "$backup_file")
        fi
        echo "DNS settings restored from backup"
    fi
}

main() {
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    
    if [ "$EUID" -ne 0 ]; then
        echo "This script requires sudo privileges to configure DNS settings."
        exec sudo "$script_dir/configure.sh" "$@"
    fi
    
    echo "DNS Configuration Tool"
    echo "======================"
    echo ""
    
    router_ip=$(get_router_ip)
    if [ -z "$router_ip" ]; then
        echo "Error: Could not detect router IP"
        exit 1
    fi
    
    backup_file=$(backup_current_dns)
    echo "Current DNS settings backed up to: $backup_file"
    echo ""
    
    echo "Running benchmark to determine fastest DNS server..."
    echo ""
    
    benchmark_output=$("$script_dir/benchmark.sh" 2>&1)
    echo "$benchmark_output"
    echo ""
    
    fastest=$(echo "$benchmark_output" | grep -E "^GOOGLE$|^CLOUDFLARE$|^ROUTER$" | head -1)
    
    if [ -z "$fastest" ]; then
        echo "Error: Could not determine fastest DNS server"
        exit 1
    fi
    
    echo "Configuring DNS servers..."
    
    case "$fastest" in
        GOOGLE)
            primary1="$GOOGLE_DNS1"
            primary2="$GOOGLE_DNS2"
            secondary1="$CLOUDFLARE_DNS1"
            secondary2="$CLOUDFLARE_DNS2"
            echo "Primary: Google DNS"
            ;;
        CLOUDFLARE)
            primary1="$CLOUDFLARE_DNS1"
            primary2="$CLOUDFLARE_DNS2"
            secondary1="$GOOGLE_DNS1"
            secondary2="$GOOGLE_DNS2"
            echo "Primary: Cloudflare DNS"
            ;;
        ROUTER)
            primary1="$router_ip"
            secondary1="$GOOGLE_DNS1"
            secondary2="$GOOGLE_DNS2"
            tertiary1="$CLOUDFLARE_DNS1"
            tertiary2="$CLOUDFLARE_DNS2"
            echo "Primary: Router DNS"
            ;;
    esac
    
    if [ "$fastest" = "ROUTER" ]; then
        networksetup -setdnsservers "$INTERFACE" "$primary1" "$secondary1" "$secondary2" "$tertiary1" "$tertiary2"
        echo "Fallback 1: Google DNS"
        echo "Fallback 2: Cloudflare DNS"
    else
        networksetup -setdnsservers "$INTERFACE" "$primary1" "$primary2" "$secondary1" "$secondary2" "$router_ip"
        echo "Fallback 1: $([ "$fastest" = "GOOGLE" ] && echo "Cloudflare" || echo "Google") DNS"
        echo "Fallback 2: Router DNS ($router_ip)"
    fi
    
    echo ""
    echo "DNS configuration applied successfully!"
    echo ""
    echo "Current DNS servers:"
    networksetup -getdnsservers "$INTERFACE"
    echo ""
    echo "To restore previous settings, run:"
    echo "  networksetup -setdnsservers $INTERFACE $(cat $backup_file | tr '\n' ' ')"
}

main "$@"

