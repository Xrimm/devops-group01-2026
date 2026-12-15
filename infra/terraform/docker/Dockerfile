# "VM" target: Ubuntu 22.04 + systemd + OpenSSH. Docker Engine, UFW, user deploy
# dan seluruh konfigurasi lain TIDAK dipasang di sini - itu tugas Ansible.
FROM jrei/systemd-ubuntu:22.04

RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      openssh-server python3 python3-apt sudo ca-certificates iproute2 iptables \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /root/.ssh /run/sshd \
 && chmod 700 /root/.ssh \
 && systemctl enable ssh

# Akses awal (bootstrap) hanya dengan kunci publik; password root tidak diset.
RUN printf 'PermitRootLogin prohibit-password\nPasswordAuthentication no\n' > /etc/ssh/sshd_config.d/99-bootstrap.conf

EXPOSE 22 80 443
