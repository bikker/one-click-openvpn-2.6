# One-Click OpenVPN

🚀 **Production-ready OpenVPN 2.6 installation script for Ubuntu servers**

A fully automated bash script that deploys and configures a secure OpenVPN 2.6 server with enterprise-grade encryption, firewall rules, and client certificates in minutes.

## ✨ Features

- **🔒 OpenVPN 2.6** - Latest version from official repositories
- **⚡ One-Click Setup** - Fully automated installation and configuration
- **🛡️ Security First** - AES-256-GCM encryption, TLS 1.3, SHA256 auth
- **🔧 Production Ready** - Firewall rules, IP forwarding, and service management
- **📦 Complete PKI** - Automatic CA and certificate generation via Easy-RSA
- **📱 Client Config** - Ready-to-use .ovpn file with embedded certificates
- **🔄 Version Detection** - Auto-detects and upgrades older OpenVPN versions
- **🌐 Multi-Ubuntu Support** - Supports Ubuntu 18.04, 20.04, 22.04, and 24.04

## 🎯 Quick Start

### Prerequisites

- Ubuntu Server (18.04, 20.04, 22.04, or 24.04)
- Root access
- Internet connection
- Open UDP port 1194 (or your custom port)

### Installation

```bash
# Download the script
wget https://raw.githubusercontent.com/bikker/one-click-openvpn-2.6/main/openvpn-2.6-production-install.sh

# Make it executable
chmod +x openvpn-2.6-production-install.sh

# Run as root
sudo ./openvpn-2.6-production-install.sh
```

That's it! The script will:
1. ✅ Install OpenVPN 2.6 from official repos
2. ✅ Set up Easy-RSA and generate certificates
3. ✅ Configure server settings and firewall rules
4. ✅ Create client configuration files
5. ✅ Start the OpenVPN service

## 📋 What Gets Installed

### OpenVPN Server Configuration
- **Port**: 1194 (UDP)
- **VPN Network**: 10.8.0.0/24
- **Encryption**: AES-256-GCM/AES-128-GCM
- **Authentication**: SHA256
- **TLS**: TLSv1.3
- **DNS**: Google DNS (8.8.8.8, 8.8.4.4)
- **Compression**: LZ4-v2

### Security Features
- Certificate-based authentication
- TLS-auth key for additional security
- 2048-bit RSA keys
- 10-year certificate validity
- Automatic firewall configuration
- IP forwarding enabled
- NAT/MASQUERADE for client traffic

## 🔧 Configuration

### Customization

Edit these variables at the top of the script before running:

```bash
CLIENT_NAME="vpndns33"          # Change client certificate name
CLIENT_PASS="BE4tu38HS"         # Client password (for reference)
OPENVPN_PORT=1194               # Change OpenVPN port
OPENVPN_PROTOCOL="udp"          # tcp or udp
```

### Server Management

```bash
# Start OpenVPN server
systemctl start openvpn@server

# Stop OpenVPN server
systemctl stop openvpn@server

# Restart OpenVPN server
systemctl restart openvpn@server

# Check status
systemctl status openvpn@server

# View logs
journalctl -u openvpn@server -f
```

### Monitoring

```bash
# View active clients
cat /var/log/openvpn-status.log

# Monitor connection logs
journalctl -u openvpn@server -f

# Monitor VPN traffic
tcpdump -i tun0 -n
```

## 📱 Client Setup

### Get Client Configuration

After installation, the script outputs a complete `.ovpn` configuration file at:
```
/etc/openvpn/client/vpndns33.ovpn
```

You can also display it with:
```bash
cat /etc/openvpn/client/vpndns33.ovpn
```

### Connect from Clients

**Windows/macOS/Linux:**
1. Download [OpenVPN Connect](https://openvpn.net/client/)
2. Import the `.ovpn` file
3. Connect

**macOS:**
1. Download [Tunnelblick](https://tunnelblick.net/)
2. Import the `.ovpn` file
3. Connect

**iOS/Android:**
1. Install OpenVPN Connect from App Store/Play Store
2. Import the `.ovpn` file
3. Connect

### Verify Connection

Once connected, verify your VPN is working:
```bash
curl ifconfig.me
```
Should return your VPN server's IP address.

## 🏗️ Technical Details

### Directory Structure
```
/etc/openvpn/
├── server.conf           # Server configuration
├── ca.crt               # Certificate Authority
├── ta.key               # TLS auth key
├── dh.pem               # Diffie-Hellman parameters
├── server/              # Server certificates
│   ├── server.crt
│   └── server.key
├── client/              # Client certificates and configs
│   ├── vpndns33.crt
│   ├── vpndns33.key
│   └── vpndns33.ovpn
├── ccd/                 # Client-specific configs
└── easy-rsa/            # PKI management
```

### Firewall Rules

The script automatically configures:
- **INPUT**: Allow UDP port 1194
- **FORWARD**: Allow traffic through tun0 interface
- **NAT**: MASQUERADE for 10.8.0.0/24 network
- **UFW**: Compatible with UFW firewall
- **Persistence**: Saves iptables rules automatically

### Supported Ubuntu Versions

| Ubuntu Version | Codename | Status |
|----------------|----------|--------|
| 18.04 LTS | Bionic | ✅ Supported |
| 20.04 LTS | Focal | ✅ Supported |
| 22.04 LTS | Jammy | ✅ Supported |
| 24.04 LTS | Noble | ✅ Supported |

## 🔒 Security Best Practices

1. **Change default credentials** - Modify `CLIENT_NAME` and `CLIENT_PASS` before running
2. **Firewall only port 1194** - Keep all other ports closed
3. **Regular updates** - Keep your system and OpenVPN updated
4. **Strong certificates** - The script uses 2048-bit RSA (can be increased to 4096)
5. **TLS-auth** - Enabled by default for additional security layer
6. **User isolation** - Server runs as `nobody:nogroup`

## 🐛 Troubleshooting

### Service won't start
```bash
# Check service status
systemctl status openvpn@server

# View detailed logs
journalctl -u openvpn@server -n 100
```

### Client can't connect
```bash
# Verify firewall rules
iptables -L -n -v
iptables -t nat -L -n -v

# Check if tun0 interface is up
ip addr show tun0

# Verify port is listening
netstat -tuln | grep 1194
```

### No internet after connecting
```bash
# Check IP forwarding
sysctl net.ipv4.ip_forward

# Verify NAT rules
iptables -t nat -L POSTROUTING -n -v
```

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit your changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

## 📝 License

This project is open source and available under the [MIT License](LICENSE).

## ⚠️ Disclaimer

This script is provided as-is for educational and production purposes. Always review and test in a non-production environment first. The author is not responsible for any issues that may arise from using this script.

## 🙏 Acknowledgments

- [OpenVPN](https://openvpn.net/) - The VPN solution
- [Easy-RSA](https://github.com/OpenVPN/easy-rsa) - PKI management
- Ubuntu community for excellent documentation

## 📞 Support

If you encounter issues:
1. Check the [Troubleshooting](#-troubleshooting) section
2. Review the [OpenVPN documentation](https://openvpn.net/community-resources/)
3. Open an issue on GitHub

---

**Made with ❤️ for secure networking**
