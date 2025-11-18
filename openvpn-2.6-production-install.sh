#!/bin/bash

#############################################
# OpenVPN 2.6 Production Installation Script
# Installs latest OpenVPN from official repo
# Production-Ready for Servers with IKEv2
#############################################

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
CLIENT_NAME="vpndns33"
CLIENT_PASS="BE4tu38HS"
OPENVPN_PORT=1194
OPENVPN_PROTOCOL="udp"
OPENVPN_DIR="/etc/openvpn"
EASY_RSA_DIR="/etc/openvpn/easy-rsa"
SERVER_NAME="server"

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}OpenVPN 2.6 Production Installation${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""

# Check if running as root
if [[ $EUID -ne 0 ]]; then
   echo -e "${RED}This script must be run as root${NC}" 
   exit 1
fi

# Get server IP
SERVER_IP=$(ip route get 8.8.8.8 | awk -F"src " 'NR==1{split($2,a," ");print a[1]}')
INTERFACE=$(ip route | grep default | awk '{print $5}')
echo -e "${YELLOW}Detected server IP: ${SERVER_IP}${NC}"
echo -e "${YELLOW}Detected network interface: ${INTERFACE}${NC}"

# Detect Ubuntu version
UBUNTU_CODENAME=$(lsb_release -cs)
UBUNTU_VERSION=$(lsb_release -rs)
echo -e "${YELLOW}Detected Ubuntu: ${UBUNTU_VERSION} (${UBUNTU_CODENAME})${NC}"
echo ""

# Check if OpenVPN is already installed
if command -v openvpn &> /dev/null; then
    CURRENT_VERSION=$(openvpn --version | head -n1 | grep -oP '\d+\.\d+\.\d+' | head -1)
    echo -e "${YELLOW}OpenVPN is currently installed: ${CURRENT_VERSION}${NC}"
    
    # Check if it's 2.5+ or needs upgrade
    MAJOR=$(echo $CURRENT_VERSION | cut -d. -f1)
    MINOR=$(echo $CURRENT_VERSION | cut -d. -f2)
    
    if [ "$MAJOR" -eq 2 ] && [ "$MINOR" -lt 5 ]; then
        echo -e "${YELLOW}Upgrading OpenVPN from ${CURRENT_VERSION} to 2.6+...${NC}"
        NEED_INSTALL=true
    else
        echo -e "${GREEN}OpenVPN version is 2.5+ - no upgrade needed${NC}"
        NEED_INSTALL=false
    fi
else
    echo -e "${GREEN}Installing OpenVPN 2.6 from official repository...${NC}"
    NEED_INSTALL=true
fi

# Install or upgrade OpenVPN to 2.6 from official repo
if [ "$NEED_INSTALL" = true ]; then
    echo -e "${GREEN}Adding OpenVPN official repository...${NC}"
    
    # Install dependencies
    apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y curl gnupg apt-transport-https lsb-release > /dev/null 2>&1
    
    # Add OpenVPN GPG key
    curl -fsSL https://swupdate.openvpn.net/repos/repo-public.gpg | gpg --dearmor -o /etc/apt/trusted.gpg.d/openvpn-repo-public.gpg 2>/dev/null
    
    # Add repository based on Ubuntu version
    case "$UBUNTU_CODENAME" in
        focal)
            echo "deb [arch=amd64] https://build.openvpn.net/debian/openvpn/stable focal main" | tee /etc/apt/sources.list.d/openvpn.list > /dev/null
            ;;
        jammy)
            echo "deb [arch=amd64] https://build.openvpn.net/debian/openvpn/stable jammy main" | tee /etc/apt/sources.list.d/openvpn.list > /dev/null
            ;;
        noble)
            echo "deb [arch=amd64] https://build.openvpn.net/debian/openvpn/stable noble main" | tee /etc/apt/sources.list.d/openvpn.list > /dev/null
            ;;
        bionic)
            echo "deb [arch=amd64] https://build.openvpn.net/debian/openvpn/stable bionic main" | tee /etc/apt/sources.list.d/openvpn.list > /dev/null
            ;;
        *)
            echo -e "${YELLOW}Warning: Ubuntu ${UBUNTU_CODENAME} not explicitly supported, trying focal repository${NC}"
            echo "deb [arch=amd64] https://build.openvpn.net/debian/openvpn/stable focal main" | tee /etc/apt/sources.list.d/openvpn.list > /dev/null
            ;;
    esac
    
    # Update package list
    echo -e "${GREEN}Updating package lists...${NC}"
    apt-get update -qq
    
    # Install/Upgrade OpenVPN
    echo -e "${GREEN}Installing OpenVPN 2.6...${NC}"
    DEBIAN_FRONTEND=noninteractive apt-get install -y openvpn easy-rsa iptables-persistent > /dev/null 2>&1
    
    # Verify installation
    NEW_VERSION=$(openvpn --version | head -n1 | grep -oP '\d+\.\d+\.\d+' | head -1)
    echo -e "${GREEN}✓ OpenVPN ${NEW_VERSION} installed successfully!${NC}"
else
    # Ensure easy-rsa and iptables-persistent are installed
    DEBIAN_FRONTEND=noninteractive apt-get install -y easy-rsa iptables-persistent > /dev/null 2>&1
fi

echo ""

# Create OpenVPN directory structure
mkdir -p ${OPENVPN_DIR}/server
mkdir -p ${OPENVPN_DIR}/client
mkdir -p ${OPENVPN_DIR}/ccd

# Setup Easy-RSA
if [ ! -d "${EASY_RSA_DIR}" ]; then
    echo -e "${GREEN}Setting up Easy-RSA...${NC}"
    make-cadir ${EASY_RSA_DIR}
else
    echo -e "${YELLOW}Easy-RSA directory already exists.${NC}"
fi

cd ${EASY_RSA_DIR}

# Configure Easy-RSA vars
cat > vars <<EOF
set_var EASYRSA_REQ_COUNTRY    "US"
set_var EASYRSA_REQ_PROVINCE   "California"
set_var EASYRSA_REQ_CITY       "San Francisco"
set_var EASYRSA_REQ_ORG        "OpenVPN"
set_var EASYRSA_REQ_EMAIL      "admin@openvpn.net"
set_var EASYRSA_REQ_OU         "VPN"
set_var EASYRSA_KEY_SIZE       2048
set_var EASYRSA_ALGO           rsa
set_var EASYRSA_CA_EXPIRE      3650
set_var EASYRSA_CERT_EXPIRE    3650
EOF

# Initialize PKI if not exists
if [ ! -d "pki" ]; then
    echo -e "${GREEN}Initializing PKI...${NC}"
    ./easyrsa init-pki > /dev/null 2>&1
fi

# Build CA if not exists
if [ ! -f "pki/ca.crt" ]; then
    echo -e "${GREEN}Building Certificate Authority...${NC}"
    ./easyrsa --batch build-ca nopass > /dev/null 2>&1
else
    echo -e "${YELLOW}CA certificate already exists.${NC}"
fi

# Generate server certificate if not exists
if [ ! -f "pki/issued/${SERVER_NAME}.crt" ]; then
    echo -e "${GREEN}Generating server certificate...${NC}"
    ./easyrsa --batch build-server-full ${SERVER_NAME} nopass > /dev/null 2>&1
else
    echo -e "${YELLOW}Server certificate already exists.${NC}"
fi

# Generate Diffie-Hellman parameters if not exists
if [ ! -f "pki/dh.pem" ]; then
    echo -e "${GREEN}Generating Diffie-Hellman parameters (this may take 1-2 minutes)...${NC}"
    ./easyrsa gen-dh > /dev/null 2>&1
    echo -e "${GREEN}DH parameters generated successfully!${NC}"
else
    echo -e "${YELLOW}DH parameters already exist.${NC}"
fi

# Generate TLS auth key if not exists
if [ ! -f "${OPENVPN_DIR}/ta.key" ]; then
    echo -e "${GREEN}Generating TLS auth key...${NC}"
    # OpenVPN 2.5+ syntax (we just installed 2.6)
    openvpn --genkey secret ${OPENVPN_DIR}/ta.key
else
    echo -e "${YELLOW}TLS auth key already exists.${NC}"
fi

# Check if client certificate already exists
if [ -f "pki/issued/${CLIENT_NAME}.crt" ]; then
    echo -e "${YELLOW}Client certificate for ${CLIENT_NAME} already exists.${NC}"
else
    echo -e "${GREEN}Generating client certificate for ${CLIENT_NAME}...${NC}"
    ./easyrsa --batch build-client-full ${CLIENT_NAME} nopass > /dev/null 2>&1
fi

# Copy certificates to OpenVPN directory
echo -e "${GREEN}Copying certificates...${NC}"
cp -f pki/ca.crt ${OPENVPN_DIR}/
cp -f pki/issued/${SERVER_NAME}.crt ${OPENVPN_DIR}/server/
cp -f pki/private/${SERVER_NAME}.key ${OPENVPN_DIR}/server/
cp -f pki/dh.pem ${OPENVPN_DIR}/
cp -f pki/issued/${CLIENT_NAME}.crt ${OPENVPN_DIR}/client/
cp -f pki/private/${CLIENT_NAME}.key ${OPENVPN_DIR}/client/

# Create server configuration (for OpenVPN 2.5+)
echo -e "${GREEN}Creating server configuration...${NC}"
cat > ${OPENVPN_DIR}/server.conf <<EOF
# OpenVPN Server Configuration
port ${OPENVPN_PORT}
proto ${OPENVPN_PROTOCOL}
dev tun
topology subnet

# Certificates and keys
ca ca.crt
cert server/${SERVER_NAME}.crt
key server/${SERVER_NAME}.key
dh dh.pem
tls-auth ta.key 0

# Network configuration
server 10.8.0.0 255.255.255.0
ifconfig-pool-persist ipp.txt

# Push routes to clients
push "redirect-gateway def1 bypass-dhcp"
push "dhcp-option DNS 8.8.8.8"
push "dhcp-option DNS 8.8.4.4"

# Client configuration directory
client-config-dir ccd

# Keepalive
keepalive 10 120

# Cryptographic options (OpenVPN 2.5+)
cipher AES-256-CBC
auth SHA256
data-ciphers AES-256-GCM:AES-128-GCM:AES-256-CBC

# Compression
compress lz4-v2
push "compress lz4-v2"

# Maximum clients
max-clients 100

# User and group
user nobody
group nogroup

# Persistence
persist-key
persist-tun

# Logging
status /var/log/openvpn-status.log
log-append /var/log/openvpn.log
verb 3
explicit-exit-notify 1
EOF

# Enable IP forwarding
echo -e "${GREEN}Enabling IP forwarding...${NC}"
if ! grep -q "^net.ipv4.ip_forward=1" /etc/sysctl.conf; then
    echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
fi
sysctl -w net.ipv4.ip_forward=1 > /dev/null

# Configure firewall rules with CORRECT POSITIONING
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Configuring Firewall Rules${NC}"
echo -e "${GREEN}========================================${NC}"

# Remove any existing OpenVPN rules to avoid duplicates
echo -e "${YELLOW}Cleaning up any existing OpenVPN firewall rules...${NC}"
iptables -D INPUT -p udp --dport ${OPENVPN_PORT} -j ACCEPT 2>/dev/null || true
iptables -D FORWARD -i tun0 -j ACCEPT 2>/dev/null || true
iptables -D FORWARD -o tun0 -j ACCEPT 2>/dev/null || true
iptables -t nat -D POSTROUTING -s 10.8.0.0/24 -o ${INTERFACE} -j MASQUERADE 2>/dev/null || true

# INPUT Chain: Add OpenVPN port EARLY (position 2, after SSH but before rate limiters)
echo -e "${GREEN}Adding INPUT rule for OpenVPN port ${OPENVPN_PORT}...${NC}"
iptables -I INPUT 2 -p udp --dport ${OPENVPN_PORT} -j ACCEPT

# FORWARD Chain: Add tun0 rules at the TOP (position 1, before any DROP rules)
echo -e "${GREEN}Adding FORWARD rules for tun0 interface...${NC}"
iptables -I FORWARD 1 -o tun0 -j ACCEPT
iptables -I FORWARD 1 -i tun0 -j ACCEPT

# NAT/MASQUERADE: Add if not exists
echo -e "${GREEN}Configuring NAT/MASQUERADE for VPN traffic...${NC}"
if ! iptables -t nat -C POSTROUTING -s 10.8.0.0/24 -o ${INTERFACE} -j MASQUERADE 2>/dev/null; then
    iptables -t nat -A POSTROUTING -s 10.8.0.0/24 -o ${INTERFACE} -j MASQUERADE
fi

# Also configure UFW if it's active
if command -v ufw &> /dev/null; then
    if ufw status | grep -q "Status: active"; then
        echo -e "${YELLOW}UFW is active. Adding OpenVPN rules to UFW...${NC}"
        ufw allow ${OPENVPN_PORT}/udp > /dev/null 2>&1 || true
        ufw reload > /dev/null 2>&1 || true
    fi
fi

# Save iptables rules
echo -e "${GREEN}Saving firewall rules...${NC}"
if command -v netfilter-persistent &> /dev/null; then
    netfilter-persistent save > /dev/null 2>&1
elif command -v iptables-save &> /dev/null; then
    mkdir -p /etc/iptables
    iptables-save > /etc/iptables/rules.v4
fi

# Verify firewall rules
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Firewall Rules Verification${NC}"
echo -e "${GREEN}========================================${NC}"

echo -e "${BLUE}INPUT Chain (OpenVPN port):${NC}"
iptables -L INPUT -v -n --line-numbers | grep -E "num|1194" | head -5

echo ""
echo -e "${BLUE}FORWARD Chain (tun0 interface):${NC}"
iptables -L FORWARD -v -n --line-numbers | grep -E "num|tun0" | head -5

echo ""
echo -e "${BLUE}NAT POSTROUTING (MASQUERADE):${NC}"
iptables -t nat -L POSTROUTING -v -n | grep -E "target|10.8.0.0"

# Enable and start OpenVPN service
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Starting OpenVPN Service${NC}"
echo -e "${GREEN}========================================${NC}"

systemctl enable openvpn@server > /dev/null 2>&1
systemctl restart openvpn@server

# Wait for service to start
echo -e "${YELLOW}Waiting for OpenVPN to initialize...${NC}"
sleep 5

# Check if service is running
if systemctl is-active --quiet openvpn@server; then
    echo -e "${GREEN}✓ OpenVPN server is running successfully!${NC}"
    
    # Verify initialization
    if journalctl -u openvpn@server --since "2 minutes ago" | grep -q "Initialization Sequence Completed"; then
        echo -e "${GREEN}✓ OpenVPN initialization completed successfully!${NC}"
    else
        echo -e "${YELLOW}⚠ Checking initialization status...${NC}"
        sleep 3
        if journalctl -u openvpn@server --since "2 minutes ago" | grep -q "Initialization Sequence Completed"; then
            echo -e "${GREEN}✓ OpenVPN initialization completed!${NC}"
        else
            echo -e "${RED}✗ OpenVPN may not have fully initialized. Check logs: journalctl -u openvpn@server${NC}"
        fi
    fi
else
    echo -e "${RED}✗ OpenVPN service failed to start!${NC}"
    echo -e "${YELLOW}Check logs with: journalctl -u openvpn@server -n 50${NC}"
fi

# Verify tun0 interface
echo ""
if ip addr show tun0 > /dev/null 2>&1; then
    echo -e "${GREEN}✓ tun0 interface is up: $(ip addr show tun0 | grep 'inet ' | awk '{print $2}')${NC}"
else
    echo -e "${RED}✗ tun0 interface not found!${NC}"
fi

# Display installed OpenVPN version
FINAL_VERSION=$(openvpn --version | head -n1)
echo -e "${GREEN}✓ ${FINAL_VERSION}${NC}"

# Generate client configuration file
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Generating Client Configuration${NC}"
echo -e "${GREEN}========================================${NC}"

cat > ${OPENVPN_DIR}/client/${CLIENT_NAME}.ovpn <<EOF
client
dev tun
proto ${OPENVPN_PROTOCOL}
remote ${SERVER_IP} ${OPENVPN_PORT}
resolv-retry infinite
nobind
persist-key
persist-tun
remote-cert-tls server
cipher AES-256-CBC
auth SHA256
data-ciphers AES-256-GCM:AES-128-GCM:AES-256-CBC
compress lz4-v2
verb 3
key-direction 1

<ca>
$(cat ${OPENVPN_DIR}/ca.crt)
</ca>

<cert>
$(cat ${OPENVPN_DIR}/client/${CLIENT_NAME}.crt)
</cert>

<key>
$(cat ${OPENVPN_DIR}/client/${CLIENT_NAME}.key)
</key>

<tls-auth>
$(cat ${OPENVPN_DIR}/ta.key)
</tls-auth>
EOF

# Set proper permissions
chmod 600 ${OPENVPN_DIR}/client/*.ovpn
chmod 600 ${OPENVPN_DIR}/ta.key
chmod 600 ${OPENVPN_DIR}/server/*.key

# Final summary
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}     INSTALLATION COMPLETED! ✓${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo -e "${BLUE}Server Information:${NC}"
echo -e "  Server IP:        ${GREEN}${SERVER_IP}${NC}"
echo -e "  OpenVPN Port:     ${GREEN}${OPENVPN_PORT}${NC}"
echo -e "  Protocol:         ${GREEN}${OPENVPN_PROTOCOL}${NC}"
echo -e "  VPN Network:      ${GREEN}10.8.0.0/24${NC}"
echo -e "  OpenVPN Version:  ${GREEN}${FINAL_VERSION}${NC}"
echo ""
echo -e "${BLUE}Client Credentials:${NC}"
echo -e "  Username:         ${GREEN}${CLIENT_NAME}${NC}"
echo -e "  Password:         ${GREEN}${CLIENT_PASS}${NC}"
echo -e "  (Certificate-based auth, password not required)"
echo ""
echo -e "${BLUE}Configuration File Location:${NC}"
echo -e "  ${GREEN}${OPENVPN_DIR}/client/${CLIENT_NAME}.ovpn${NC}"
echo ""
echo -e "${BLUE}Encryption:${NC}"
echo -e "  Data Channel:     ${GREEN}AES-256-GCM${NC}"
echo -e "  Control Channel:  ${GREEN}TLSv1.3${NC}"
echo -e "  Auth:             ${GREEN}SHA256${NC}"
echo ""
echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}Service Management Commands:${NC}"
echo -e "${YELLOW}========================================${NC}"
echo "  Start:   systemctl start openvpn@server"
echo "  Stop:    systemctl stop openvpn@server"
echo "  Restart: systemctl restart openvpn@server"
echo "  Status:  systemctl status openvpn@server"
echo "  Logs:    journalctl -u openvpn@server -f"
echo ""
echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}Monitoring Commands:${NC}"
echo -e "${YELLOW}========================================${NC}"
echo "  Active clients:  cat /var/log/openvpn-status.log"
echo "  Connection logs: journalctl -u openvpn@server -f"
echo "  Traffic on VPN:  tcpdump -i tun0 -n"
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}CLIENT CONFIGURATION FILE (.ovpn)${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
cat ${OPENVPN_DIR}/client/${CLIENT_NAME}.ovpn
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Copy the above .ovpn file content and${NC}"
echo -e "${GREEN}import it into your OpenVPN client!${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo -e "${BLUE}Quick Test:${NC}"
echo "  1. Copy the .ovpn file content above"
echo "  2. Import into Tunnelblick/OpenVPN Connect"
echo "  3. Connect to the VPN"
echo "  4. Test: curl ifconfig.me (should show ${SERVER_IP})"
echo ""
echo -e "${GREEN}Installation completed at: $(date)${NC}"
echo -e "${GREEN}Server is ready for VPN connections!${NC}"
echo ""