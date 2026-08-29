#!/bin/bash

# Warna Vibrant / RGB ANSI
RED='\033[1;31m'
ORANGE='\033[1;33m'
YELLOW='\033[1;93m'
GREEN='\033[1;32m'
CYAN='\033[1;36m'
PURPLE='\033[1;35m'
NC='\033[0m' # No Color

clear

# ASCII ART HEADER: SSH UNLOCK (BERWARNA GRADASI)
echo -e "${RED}  ____ ____  _   _   _   _ _  _ _     ___   ____ _  __${NC}"
echo -e "${ORANGE} / ___/ ___|| | | | | | | | \\| | |   / _ \\ / ___| |/ /${NC}"
echo -e "${YELLOW} \\___ \\___ \\| |_| | | | | | . \` | |  | | | | |   | ' / ${NC}"
echo -e "${GREEN}  ___) |__) |  _  | | |_| | |\\  | |__| |_| | |___| . \\ ${NC}"
echo -e "${CYAN} |____/____/|_| |_|  \\___/|_| \\_|_____\\___/ \\____|_|\\_\\${NC}"
echo -e "${PURPLE}========================================================${NC}"
echo -e "${YELLOW}           SSH TAHAP MAX UNLOCKER (FULL POWER)          ${NC}"
echo -e "${PURPLE}========================================================${NC}\n"

# 1. Cek Privilege Root
if [ "$EUID" -ne 0 ]; then
  echo -e "${RED}[ERROR] Script ini wajib dijalankan dengan 'sudo' atau 'root'!${NC}"
  exit 1
fi

TARGET_USER=${SUDO_USER:-$USER}

# 2. Pengaturan Port SSH
echo -e "${CYAN}[?] Pilih Pengaturan Port SSH:${NC}"
echo -e "  1) Pakai Port 22 SAJA"
echo -e "  2) Pakai Port Custom SAJA (Misal: 2222)"
echo -e "  3) Pakai DUA PORT Sekaligus (Port 22 DAN Port Custom)"
read -p "[+] Pilih opsi (1/2/3) [default: 3]: " PORT_OPTION
PORT_OPTION=${PORT_OPTION:-3}

if [ "$PORT_OPTION" == "1" ]; then
    SSH_PORTS="Port 22"
    FW_PORTS="22"
elif [ "$PORT_OPTION" == "2" ]; then
    read -p "[+] Masukkan Port SSH Baru [default: 2222]: " NEW_PORT
    NEW_PORT=${NEW_PORT:-2222}
    SSH_PORTS="Port $NEW_PORT"
    FW_PORTS="$NEW_PORT"
else
    read -p "[+] Masukkan Port Custom Tambahan [default: 2222]: " NEW_PORT
    NEW_PORT=${NEW_PORT:-2222}
    SSH_PORTS="Port 22\nPort $NEW_PORT"
    FW_PORTS="22 $NEW_PORT"
fi

# 3. Set Password User
echo -e "\n${CYAN}[+] Set password baru untuk user '${TARGET_USER}':${NC}"
passwd "$TARGET_USER"
if [ $? -ne 0 ]; then
    echo -e "${RED}[-] Gagal mengubah password! Script dibatalkan.${NC}"
    exit 1
fi

# Set Password Root jika target user bukan root
if [ "$TARGET_USER" != "root" ]; then
    read -p "[?] Set password untuk user 'root' sekalian? (y/n) [default: y]: " ALLOW_ROOT
    ALLOW_ROOT=${ALLOW_ROOT:-y}
    if [[ "$ALLOW_ROOT" =~ ^[Yy]$ ]]; then
        echo -e "${CYAN}[+] Set password untuk 'root':${NC}"
        passwd root
    fi
fi

echo -e "\n${CYAN}[*] Membersihkan pengunci bawaan VPS/Cloud-Init...${NC}"
if [ -d "/etc/ssh/sshd_config.d" ]; then
    for f in /etc/ssh/sshd_config.d/*.conf; do
        if [ -f "$f" ]; then
            sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/g' "$f"
            sed -i 's/PermitRootLogin no/PermitRootLogin yes/g' "$f"
            sed -i 's/PermitRootLogin prohibit-password/PermitRootLogin yes/g' "$f"
        fi
    done
fi

echo -e "${CYAN}[*] Mengaplikasikan Konfigurasi MAX SSH...${NC}"

# Backup config lama
cp /etc/ssh/sshd_config /etc/ssh/sshd_config.bak_$(date +%Y%m%d_%H%M%S)

# Tulis konfigurasi custom dengan prioritas tertinggi
mkdir -p /etc/ssh/sshd_config.d/
cat <<EOF > /etc/ssh/sshd_config.d/99-max-unlock.conf
$(echo -e "$SSH_PORTS")
PasswordAuthentication yes
KbdInteractiveAuthentication yes
ChallengeResponseAuthentication yes
PermitRootLogin yes
PubkeyAuthentication yes
MaxAuthTries 100
UseDNS no
GSSAPIAuthentication no
ClientAliveInterval 60
ClientAliveCountMax 120
UsePAM yes
EOF

# Update file sshd_config utama
sed -i "s/^#\?PasswordAuthentication .*/PasswordAuthentication yes/" /etc/ssh/sshd_config
sed -i "s/^#\?PermitRootLogin .*/PermitRootLogin yes/" /etc/ssh/sshd_config
sed -i "s/^#\?MaxAuthTries .*/MaxAuthTries 100/" /etc/ssh/sshd_config
sed -i "s/^#\?UseDNS .*/UseDNS no/" /etc/ssh/sshd_config

# Fix khusus Ubuntu 24.04 (Switch ssh.socket ke ssh.service)
if systemctl is-active --quiet ssh.socket 2>/dev/null; then
    echo -e "${CYAN}[+] Menyesuaikan SSH Socket di Ubuntu 24.04...${NC}"
    systemctl disable --now ssh.socket >/dev/null 2>&1
    systemctl enable --now ssh.service >/dev/null 2>&1
fi

# Buka Firewall (UFW & Firewalld)
for port in $FW_PORTS; do
    if command -v ufw > /dev/null && ufw status | grep -q "active"; then
        echo -e "${CYAN}[+] Membuka port $port di UFW...${NC}"
        ufw allow "$port"/tcp >/dev/null 2>&1
    fi

    if command -v firewall-cmd > /dev/null && firewall-cmd --state | grep -q "running"; then
        echo -e "${CYAN}[+] Membuka port $port di Firewalld...${NC}"
        firewall-cmd --permanent --add-port="$port"/tcp >/dev/null 2>&1
    fi
done

if command -v firewall-cmd > /dev/null && firewall-cmd --state | grep -q "running"; then
    firewall-cmd --reload >/dev/null 2>&1
fi

# Test Sintaks & Restart Service
if sshd -t; then
    systemctl restart ssh 2>/dev/null || systemctl restart sshd 2>/dev/null
    
    echo -e "\n${GREEN}"
    echo -e "  _  _ _  _ _    ___   ____ _  __ _____ ___  "
    echo -e " | || | \\| | |  / _ \\ / ___| |/ /| ____|  _ \\ "
    echo -e " | || | . \` | | | | | | |   | ' < |  _| | | | |"
    echo -e " |____|_|\\_|___|\\___/ \\____|_|\\_\\|____|_| |_| UNLOCKED!"
    echo -e "${NC}"
    echo -e "${GREEN}==================================================${NC}"
    echo -e " Status SSH          : ${GREEN}TAHAP MAX UNLOCKED${NC}"
    echo -e " Port Aktif          : ${YELLOW}$FW_PORTS${NC}"
    echo -e " Password Auth       : ${GREEN}ENABLED${NC}"
    echo -e " Root Login          : ${GREEN}ENABLED${NC}"
    echo -e " Fast Login (No DNS) : ${GREEN}ENABLED${NC}"
    echo -e " Anti Disconnect     : ${GREEN}ENABLED${NC}"
    echo -e "${GREEN}==================================================${NC}"
    echo -e "${YELLOW}PERINGATAN: JANGAN tutup terminal ini dulu!${NC}"
    echo -e "Buka tab terminal / PuTTY baru dan tes login:"
    for port in $FW_PORTS; do
        echo -e "  ${CYAN}ssh -p $port $TARGET_USER@<IP_SERVER>${NC}"
    done
    echo ""
else
    echo -e "${RED}[-] Terjadi kesalahan sintaks SSH! Mengembalikan backup...${NC}"
    rm -f /etc/ssh/sshd_config.d/99-max-unlock.conf
    exit 1
fi
