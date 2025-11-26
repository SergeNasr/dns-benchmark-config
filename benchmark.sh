#!/bin/bash

set -uo pipefail

GOOGLE_DNS1="8.8.8.8"
GOOGLE_DNS2="8.8.4.4"
CLOUDFLARE_DNS1="1.1.1.1"
CLOUDFLARE_DNS2="1.0.0.1"

get_router_ip() {
    local gateway=$(route -n get default 2>/dev/null | grep gateway | awk '{print $2}')
    if [ -z "$gateway" ]; then
        gateway=$(netstat -rn | grep default | awk '{print $2}' | head -1)
    fi
    echo "$gateway"
}

test_dns() {
    local dns_server=$1
    local name=$2
    local total=0
    local count=5
    local test_domains=("google.com" "cloudflare.com" "github.com" "stackoverflow.com" "reddit.com")
    
    echo -n "Testing $name ($dns_server)... " >&2
    
    for domain in "${test_domains[@]}"; do
        local time=$(dig @"$dns_server" "$domain" +noall +stats 2>/dev/null | grep "Query time:" | awk '{print $4}')
        if [ -n "$time" ] && [ "$time" -gt 0 ]; then
            total=$((total + time))
        else
            echo "FAILED" >&2
            return 1
        fi
    done
    
    local avg=$((total / count))
    echo "${avg}ms" >&2
    echo "$avg"
}

main() {
    echo "DNS Benchmark Tool"
    echo "=================="
    echo ""
    
    router_ip=$(get_router_ip)
    if [ -z "$router_ip" ]; then
        echo "Error: Could not detect router IP"
        exit 1
    fi
    
    echo "Router IP: $router_ip"
    echo ""
    
    google_avg=$(test_dns "$GOOGLE_DNS1" "Google DNS" 2>/dev/null) || google_result=1
    google_result=${google_result:-0}
    
    cloudflare_avg=$(test_dns "$CLOUDFLARE_DNS1" "Cloudflare DNS" 2>/dev/null) || cloudflare_result=1
    cloudflare_result=${cloudflare_result:-0}
    
    router_avg=$(test_dns "$router_ip" "Router DNS" 2>/dev/null) || router_result=1
    router_result=${router_result:-0}
    
    echo ""
    echo "Results:"
    echo "--------"
    
    if [ ${google_result:-0} -eq 0 ] && [ -n "$google_avg" ]; then
        echo "Google DNS ($GOOGLE_DNS1): ${google_avg}ms"
    else
        echo "Google DNS ($GOOGLE_DNS1): FAILED"
        google_avg=9999
    fi
    
    if [ ${cloudflare_result:-0} -eq 0 ] && [ -n "$cloudflare_avg" ]; then
        echo "Cloudflare DNS ($CLOUDFLARE_DNS1): ${cloudflare_avg}ms"
    else
        echo "Cloudflare DNS ($CLOUDFLARE_DNS1): FAILED"
        cloudflare_avg=9999
    fi
    
    if [ ${router_result:-0} -eq 0 ] && [ -n "$router_avg" ]; then
        echo "Router DNS ($router_ip): ${router_avg}ms"
    else
        echo "Router DNS ($router_ip): FAILED"
        router_avg=9999
    fi
    
    echo ""
    
    if [ $google_avg -lt $cloudflare_avg ] && [ $google_avg -lt $router_avg ]; then
        echo "Fastest: Google DNS"
        echo "GOOGLE"
    elif [ $cloudflare_avg -lt $router_avg ]; then
        echo "Fastest: Cloudflare DNS"
        echo "CLOUDFLARE"
    else
        echo "Fastest: Router DNS"
        echo "ROUTER"
    fi
}

main "$@"

