#!/bin/bash

# Warna Terminal
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

clear
echo -e "${CYAN}"
cat << "EOF"
███████╗███████╗██╗  ██╗    ██╗  ██╗███╗   ██╗██╗      ██████╗  ██████╗██╗  ██╗
██╔════╝██╔════╝██║  ██║    ██║  ██║████╗  ██║██║     ██╔═══██╗██╔════╝██║  ██╗
███████╗███████╗███████║    ██║  ██║██╔██╗ ██║██║     ██║   ██║██║     █████╔╝
╚════██║╚════██║██╔══██║    ██║  ██║██║╚██╗██║██║     ██║   ██║██║     ██╔═██╗
███████║███████║██║  ██║    ╚█████╔╝██║ ╚████║███████╗╚██████╔╝╚██████╗██║  ██╗
╚══════╝╚══════╝╚═╝  ╚═╝     ╚════╝ ╚═╝  ╚═══╝╚══════╝ ╚═════╝  ╚═════╝╚═╝  ╚═╝
                    [ TOTAL UNLOCK & SSH SETUP ]
EOF
echo -e "${NC}"

# 1. Cek Hak Akses Root
if [ "$EUID" -ne 0 ]; then
  echo -e "${RED}[!] Error: Script ini wajib dijalankan sebagai ROOT / SUDO!${NC}"
  exit 1
fi

# 2. Custom Password Root
echo -e "${YELLOW}[1/5] KONFIGURASI PASSWORD ROOT${NC}"
read -sp "[?] Masukkan Password Root Baru: " NEW_PASS
echo ""
if [ -n "$NEW_PASS" ]; then
    echo "root:$NEW_PASS" | chpasswd
    echo -e "${GREEN}[+] Password root berhasil diubah!${NC}"
else
    echo -e "${RED}[!] Password kosong, melewati penggantian password.${NC}"
fi

# 3. Disable SELinux (Biang kerok RHEL/CentOS/Alma)
if command -v setenforce > /dev/null 2>&1; then
    setenforce 0 2>/dev/null
    sed -i 's/^SELINUX=.*/SELINUX=disabled/' /etc/selinux/config 2>/dev/null
    echo -e "${GREEN}[+] SELinux dinonaktifkan (Permissive/Disabled).${NC}"
fi

# 4. Flush & Disable Semua Firewall (UFW, Firewalld, IPTables, IP6Tables)
echo -e "\n${YELLOW}[2/5] UNLOCK SEMUA FIREWALL & PORT${NC}"

if command -v ufw > /dev/null 2>&1; then
    ufw disable > /dev/null 2>&1
    echo -e "${GREEN}[+] UFW Firewall dinonaktifkan.${NC}"
fi

if systemctl is-active --quiet firewalld 2>/dev/null; then
    systemctl stop firewalld 2>/dev/null
    systemctl disable firewalld 2>/dev/null
    echo -e "${GREEN}[+] Firewalld dinonaktifkan.${NC}"
fi

# Reset Total IPTables & IP6Tables
if command -v iptables > /dev/null 2>&1; then
    iptables -F && iptables -X && iptables -t nat -F && iptables -t nat -X && iptables -t mangle -F && iptables -t mangle -X
    iptables -P INPUT ACCEPT
    iptables -P FORWARD ACCEPT
    iptables -P OUTPUT ACCEPT
fi

if command -v ip6tables > /dev/null 2>&1; then
    ip6tables -F && ip6tables -X && ip6tables -t nat -F && ip6tables -t nat -X && ip6tables -t mangle -F && ip6tables -t mangle -X
    ip6tables -P INPUT ACCEPT
    ip6tables -P FORWARD ACCEPT
    ip6tables -P OUTPUT ACCEPT
fi
echo -e "${GREEN}[+] IPTables & IP6Tables di-flush. Semua Port 100% Terbuka!${NC}"

# 5. Fix & Bypass Config SSH + Cloud-Init Override
echo -e "\n${YELLOW}[3/5] UNLOCK SSH (ROOT + PASSWORD LOGIN)${NC}"

# Hapus pengunci bawaan Cloud-Init (AWS/DigitalOcean/Hetzner)
rm -f /etc/ssh/sshd_config.d/*cloud* 2>/dev/null
rm -f /etc/ssh/sshd_config.d/50-cloud-init.conf 2>/dev/null

# Tulis override config prioritas paling tinggi
mkdir -p /etc/ssh/sshd_config.d
cat <<EOF > /etc/ssh/sshd_config.d/99-total-unlock.conf
PermitRootLogin yes
PasswordAuthentication yes
PubkeyAuthentication yes
KbdInteractiveAuthentication yes
ChallengeResponseAuthentication yes
UsePAM yes
EOF

# Update file utama /etc/ssh/sshd_config
sed -i 's/^#*PermitRootLogin.*/PermitRootLogin yes/' /etc/ssh/sshd_config
sed -i 's/^#*PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config
sed -i 's/^#*PubkeyAuthentication.*/PubkeyAuthentication yes/' /etc/ssh/sshd_config
sed -i 's/^#*UsePAM.*/UsePAM yes/' /etc/ssh/sshd_config

# Restart Service SSH (Mencakup berbagai distro)
systemctl restart ssh 2>/dev/null || systemctl restart sshd 2>/dev/null || service ssh restart 2>/dev/null || service sshd restart 2>/dev/null
echo -e "${GREEN}[+] Service SSH di-restart. Root Login & Password Auth Aktif!${NC}"

# 6. Generate SSH Public Key Pair
echo -e "\n${YELLOW}[4/5] GENERATE SSH KEY PAIR (Ed25519)${NC}"
mkdir -p ~/.ssh
chmod 700 ~/.ssh

KEY_PATH="$HOME/.ssh/id_ed25519"
rm -f "$KEY_PATH" "$KEY_PATH.pub"

# Generate Key ed25519
ssh-keygen -t ed25519 -f "$KEY_PATH" -N "" -q -C "vps-root-key"

# Injeksi ke authorized_keys
cat "${KEY_PATH}.pub" >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
sort -u ~/.ssh/authorized_keys -o ~/.ssh/authorized_keys

# Simpan ke file public_key.txt
cp "${KEY_PATH}.pub" ./public_key.txt

echo -e "\n${CYAN}====================================================${NC}"
echo -e "${GREEN}[V] PROSES UNLOCK SELESAI SEPENUHNYA!${NC}"
echo -e "${CYAN}====================================================${NC}"
echo -e "${YELLOW}File Public Key : ${NC}./public_key.txt"
echo -e "${YELLOW}Isi Public Key  :${NC}"
echo -e "${CYAN}"
cat ./public_key.txt
echo -e "${NC}"
echo -e "${CYAN}====================================================${NC}"
