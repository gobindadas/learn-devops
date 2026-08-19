#!/usr/bin/env bash
# =============================================================================
# Linux Commands Cheatsheet for DevOps Engineers
# =============================================================================
# This file is a reference, not a runnable script. Commands are commented out
# so you can read them safely and copy individual lines to try in a terminal.
#
# Tip: Use 'man <command>' or '<command> --help' for full documentation.
# =============================================================================

set -euo pipefail


# =============================================================================
# 1. FILE OPERATIONS
# =============================================================================

# --- Listing files ---
# ls -la                        # Long listing with hidden files
# ls -lah                       # Human-readable sizes
# ls -lt                        # Sort by modification time (newest first)
# ls -lS                        # Sort by file size (largest first)
# ls -R                         # Recursive listing

# --- Finding files ---
# find /var/log -name "*.log"                 # Find by name (case-sensitive)
# find /var/log -iname "*.log"                # Find by name (case-insensitive)
# find / -type f -size +100M                  # Files larger than 100MB
# find /tmp -type f -mtime +7 -delete         # Delete files older than 7 days
# find . -type f -name "*.sh" -exec chmod +x {} \;   # Execute command on results
# find . -type f -newer reference_file        # Files newer than reference_file
# find . -maxdepth 2 -name "*.conf"           # Limit search depth
# locate filename                             # Fast search using prebuilt index (updatedb)

# --- Copying, moving, removing ---
# cp -a source/ dest/           # Archive copy (preserves permissions, symlinks, timestamps)
# cp -r source/ dest/           # Recursive copy
# mv old_name new_name          # Rename or move
# rm -rf directory/             # Force-remove directory (USE WITH CAUTION)
# rm -i file.txt                # Interactive remove (confirm before each file)

# --- Permissions and ownership ---
# chmod 755 script.sh           # rwxr-xr-x (owner: rwx, group: r-x, other: r-x)
# chmod u+x script.sh           # Add execute for owner only
# chmod -R g+w directory/       # Recursively add group write
# chmod o-rwx file.txt          # Remove all permissions for others
# chown user:group file.txt     # Change owner and group
# chown -R user:group dir/      # Recursive ownership change
# chgrp developers project/     # Change group only

# --- Links ---
# ln -s /path/to/target link_name   # Create symbolic link (soft link)
# ln /path/to/target link_name      # Create hard link
# readlink -f symlink               # Resolve full path of a symlink

# --- Syncing files ---
# rsync -avz source/ dest/                        # Archive, verbose, compressed
# rsync -avz --delete source/ dest/                # Mirror (delete extra files in dest)
# rsync -avz -e ssh source/ user@host:/dest/       # Sync over SSH
# rsync -avz --exclude='*.log' source/ dest/       # Exclude patterns
# rsync --dry-run -avz source/ dest/               # Preview changes without applying


# =============================================================================
# 2. PROCESS MANAGEMENT
# =============================================================================

# --- Viewing processes ---
# ps aux                        # All processes with full details (BSD syntax)
# ps -ef                        # All processes (POSIX syntax)
# ps -eo pid,user,%cpu,%mem,cmd --sort=-%cpu | head -20  # Top CPU consumers
# ps -eo pid,user,%mem,rss,cmd --sort=-%mem | head -20   # Top memory consumers
# ps --forest                   # Show process tree
# pstree -p                     # Process tree with PIDs

# --- Interactive monitoring ---
# top                           # Real-time process monitor (press 'q' to quit)
# htop                          # Enhanced interactive process viewer
# top -bn1 | head -20           # Non-interactive: single snapshot, top 20 lines

# --- Killing processes ---
# kill PID                      # Send SIGTERM (graceful shutdown)
# kill -9 PID                   # Send SIGKILL (force kill -- last resort)
# kill -HUP PID                 # Send SIGHUP (reload configuration)
# killall process_name           # Kill all processes by name
# pkill -f "pattern"            # Kill processes matching a pattern
# pkill -u username             # Kill all processes owned by a user

# --- Process priority ---
# nice -n 10 command            # Start with lower priority (10, range: -20 to 19)
# renice -n 5 -p PID            # Change priority of running process

# --- Background and foreground ---
# command &                     # Run in background
# nohup command &               # Run in background, survive logout
# jobs                          # List background jobs
# fg %1                         # Bring job 1 to foreground
# bg %1                         # Resume stopped job in background
# disown %1                     # Detach job from shell


# =============================================================================
# 3. USER MANAGEMENT
# =============================================================================

# --- Creating and modifying users ---
# useradd -m -s /bin/bash username          # Create user with home dir and bash shell
# useradd -m -G wheel,developers username   # Create user in supplementary groups
# usermod -aG wheel username                # Add user to group (KEEP -a to append)
# usermod -s /sbin/nologin username          # Disable interactive login
# userdel -r username                       # Delete user and their home directory

# --- Passwords ---
# passwd username               # Set or change password
# passwd -l username            # Lock account
# passwd -u username            # Unlock account
# chage -l username             # View password aging info
# chage -M 90 username          # Set max password age to 90 days

# --- Groups ---
# groupadd developers           # Create a group
# groupdel developers           # Delete a group
# groups username               # Show groups for a user
# id username                   # Show UID, GID, and groups

# --- Sudo ---
# visudo                        # Edit /etc/sudoers safely (syntax validation)
# sudo -l                       # List allowed sudo commands for current user
# sudo -u otheruser command     # Run command as another user
# sudo -i                       # Start an interactive root shell

# --- Information ---
# who                           # Currently logged-in users
# w                             # Logged-in users and their activity
# last                          # Login history
# lastlog                       # Most recent login for all users


# =============================================================================
# 4. NETWORK COMMANDS
# =============================================================================

# --- IP and interfaces ---
# ip addr show                  # Show IP addresses on all interfaces
# ip addr add 192.168.1.10/24 dev eth0      # Add IP to interface
# ip link set eth0 up           # Bring interface up
# ip link set eth0 down         # Bring interface down
# ip route show                 # Show routing table
# ip route add default via 192.168.1.1      # Add default gateway
# ip neigh show                 # Show ARP table (neighbors)

# --- Socket statistics ---
# ss -tuln                      # Listening TCP/UDP sockets with port numbers
# ss -tunap                     # All connections with process names
# ss -s                         # Socket summary statistics
# ss -o state established       # Established connections with timers

# --- Legacy (still widely used) ---
# netstat -tuln                 # Listening ports (deprecated, use ss)
# netstat -anp                  # All connections with PIDs

# --- HTTP and downloads ---
# curl -I https://example.com               # Fetch HTTP headers only
# curl -o file.tar.gz https://example.com/file.tar.gz  # Download to file
# curl -s https://api.example.com/data | jq '.'        # Fetch JSON and pretty-print
# curl -X POST -H "Content-Type: application/json" \
#   -d '{"key":"value"}' https://api.example.com       # POST request
# wget -q https://example.com/file.tar.gz   # Download quietly
# wget -r -np https://example.com/docs/     # Recursive download

# --- DNS ---
# dig example.com                # DNS lookup (detailed)
# dig +short example.com         # DNS lookup (short answer)
# dig @8.8.8.8 example.com       # Query a specific DNS server
# nslookup example.com           # Simpler DNS lookup
# host example.com               # Another DNS lookup tool
# cat /etc/resolv.conf           # Check configured DNS servers

# --- Connectivity ---
# ping -c 4 example.com          # Send 4 ICMP echo requests
# traceroute example.com         # Trace packet route to destination
# mtr example.com                # Combines ping and traceroute (interactive)

# --- Packet capture ---
# tcpdump -i eth0                # Capture packets on interface
# tcpdump -i eth0 port 80        # Capture HTTP traffic only
# tcpdump -i eth0 -w capture.pcap           # Write capture to file
# tcpdump -r capture.pcap        # Read capture file
# tcpdump -i eth0 host 10.0.0.5 and port 443  # Filter by host and port

# --- Port scanning ---
# nmap -sT localhost              # TCP connect scan on localhost
# nmap -sV -p 1-1000 target      # Service version detection on ports 1-1000
# nmap -O target                  # OS detection


# =============================================================================
# 5. DISK MANAGEMENT
# =============================================================================

# --- Disk usage ---
# df -h                          # File system disk space (human-readable)
# df -i                          # Inode usage (can run out even with free space)
# du -sh /var/log                 # Size of a directory
# du -h --max-depth=1 /          # Size of top-level directories
# du -ah /var/log | sort -rh | head -20   # Largest files in directory

# --- Block devices ---
# lsblk                          # List block devices in tree format
# lsblk -f                       # Show file system type and UUIDs
# blkid                          # Show UUIDs and types for all partitions
# fdisk -l                       # List partition tables (requires root)

# --- Mounting ---
# mount /dev/sdb1 /mnt/data      # Mount a partition
# umount /mnt/data               # Unmount
# mount -o remount,rw /          # Remount root filesystem as read-write
# cat /etc/fstab                 # View persistent mount configuration
# findmnt                        # Show mounted file systems in tree format

# --- LVM (Logical Volume Manager) ---
# pvs                            # List physical volumes
# vgs                            # List volume groups
# lvs                            # List logical volumes
# pvcreate /dev/sdb              # Initialize disk as physical volume
# vgcreate myvg /dev/sdb         # Create volume group
# lvcreate -L 10G -n mylv myvg   # Create 10GB logical volume
# lvextend -L +5G /dev/myvg/mylv # Extend logical volume by 5GB
# resize2fs /dev/myvg/mylv       # Resize ext4 filesystem after lvextend
# xfs_growfs /mnt/data           # Resize XFS filesystem (cannot shrink)


# =============================================================================
# 6. SYSTEM INFORMATION
# =============================================================================

# uname -a                       # Kernel version and system architecture
# hostnamectl                    # Hostname and OS information
# cat /etc/os-release            # Distribution details
# uptime                         # How long the system has been running, load averages
# uptime -p                      # Pretty-print uptime
# dmesg | tail -50               # Recent kernel messages (boot, hardware, errors)
# dmesg -T                       # Kernel messages with human-readable timestamps
# lscpu                          # CPU architecture information
# free -h                        # Memory usage (human-readable)
# cat /proc/meminfo              # Detailed memory information
# lspci                          # List PCI devices (NICs, GPUs, etc.)
# lsusb                          # List USB devices
# dmidecode -t memory            # Hardware memory details (requires root)
# timedatectl                    # Time zone and NTP sync status
# cat /proc/cmdline              # Kernel boot parameters


# =============================================================================
# 7. PACKAGE MANAGEMENT
# =============================================================================

# --- RHEL / CentOS / Fedora (dnf, formerly yum) ---
# dnf install package_name       # Install a package
# dnf remove package_name        # Remove a package
# dnf update                     # Update all packages
# dnf update package_name        # Update a specific package
# dnf search keyword             # Search for packages
# dnf info package_name          # Show package details
# dnf list installed             # List installed packages
# dnf provides "*/filename"      # Find which package provides a file
# dnf repolist                   # List enabled repositories
# dnf history                    # View transaction history
# dnf history undo last          # Undo last transaction
# rpm -qa                        # List all installed RPMs
# rpm -qf /path/to/file          # Find which package owns a file
# rpm -ql package_name           # List files in a package

# --- Ubuntu / Debian (apt) ---
# apt update                     # Refresh package index
# apt install package_name       # Install a package
# apt remove package_name        # Remove (keep config files)
# apt purge package_name         # Remove including config files
# apt upgrade                    # Upgrade all packages
# apt search keyword             # Search for packages
# apt show package_name          # Show package details
# apt list --installed           # List installed packages
# dpkg -l                        # List all installed packages (dpkg level)
# dpkg -L package_name           # List files installed by a package
# dpkg -S /path/to/file          # Find which package owns a file


# =============================================================================
# 8. SYSTEMD COMMANDS
# =============================================================================

# --- Service management ---
# systemctl start service_name        # Start a service
# systemctl stop service_name         # Stop a service
# systemctl restart service_name      # Restart a service
# systemctl reload service_name       # Reload config without restarting
# systemctl enable service_name       # Start on boot
# systemctl disable service_name      # Do not start on boot
# systemctl enable --now service_name # Enable and start immediately
# systemctl status service_name       # Show service status and recent logs
# systemctl is-active service_name    # Check if running (returns active/inactive)
# systemctl is-enabled service_name   # Check if enabled at boot
# systemctl list-units --type=service --state=running  # List running services
# systemctl list-unit-files --type=service             # List all service unit files
# systemctl daemon-reload             # Reload unit files after changes
# systemctl mask service_name         # Completely prevent a service from starting
# systemctl unmask service_name       # Reverse a mask

# --- Journalctl (systemd log viewer) ---
# journalctl -u service_name          # Logs for a specific service
# journalctl -u service_name -f       # Follow (tail) logs in real time
# journalctl -u service_name --since "1 hour ago"     # Logs from last hour
# journalctl -u service_name --since "2026-01-01" --until "2026-01-02"
# journalctl -p err                   # Only error-level and above
# journalctl -b                       # Logs from current boot
# journalctl -b -1                    # Logs from previous boot
# journalctl --disk-usage             # How much disk space logs consume
# journalctl --vacuum-size=500M       # Shrink logs to 500MB

# --- Targets (runlevels) ---
# systemctl get-default               # Current default target (e.g., multi-user)
# systemctl set-default multi-user.target   # Boot to CLI (no GUI)
# systemctl set-default graphical.target    # Boot to GUI
# systemctl isolate rescue.target     # Switch to single-user/rescue mode


# =============================================================================
# 9. SELINUX COMMANDS
# =============================================================================

# SELinux (Security-Enhanced Linux) enforces mandatory access control policies.
# It is enabled by default on RHEL/CentOS/Fedora.

# --- Status ---
# getenforce                     # Show current mode: Enforcing, Permissive, or Disabled
# sestatus                       # Detailed SELinux status
# cat /etc/selinux/config        # Persistent SELinux configuration

# --- Mode changes ---
# setenforce 0                   # Switch to Permissive (temporary, until reboot)
# setenforce 1                   # Switch to Enforcing (temporary, until reboot)
# (Edit /etc/selinux/config to change persistently)

# --- Contexts ---
# ls -Z /var/www/html            # View file SELinux contexts
# ps -eZ | grep httpd            # View process SELinux contexts
# chcon -t httpd_sys_content_t /var/www/html/index.html  # Change file context (temp)
# restorecon -Rv /var/www/html   # Restore default contexts recursively

# --- Policy management ---
# semanage fcontext -l | grep httpd    # List file context rules for httpd
# semanage fcontext -a -t httpd_sys_content_t "/myapp(/.*)?"  # Add custom rule
# restorecon -Rv /myapp                # Apply after adding rule
# semanage port -l | grep http         # List allowed ports for http
# semanage port -a -t http_port_t -p tcp 8080  # Allow httpd to bind to port 8080
# semanage boolean -l | grep httpd     # List booleans related to httpd
# setsebool -P httpd_can_network_connect on    # Allow httpd to make network connections

# --- Troubleshooting ---
# ausearch -m avc -ts recent     # Search for recent SELinux denials
# audit2why < /var/log/audit/audit.log   # Explain why access was denied
# audit2allow -a -M mypolicy     # Generate policy module from denials
# semodule -i mypolicy.pp        # Install custom policy module
# sealert -a /var/log/audit/audit.log    # Detailed SELinux alert analysis (setroubleshoot)


# =============================================================================
# 10. PERFORMANCE TROUBLESHOOTING
# =============================================================================

# --- CPU and load ---
# vmstat 1 5                     # Virtual memory stats, 1-second intervals, 5 samples
# mpstat -P ALL 1                # Per-CPU utilization
# sar -u 1 5                     # CPU utilization over time

# --- Memory ---
# vmstat -s                      # Memory statistics summary
# slabtop                        # Kernel slab cache usage (top-like)

# --- Disk I/O ---
# iostat -xz 1 5                 # Extended disk I/O stats, 1-second intervals
# iotop                          # Per-process I/O usage (interactive)

# --- System activity ---
# sar -r 1 5                     # Memory utilization over time
# sar -n DEV 1 5                 # Network interface statistics
# sar -b 1 5                     # I/O transfer rates
# sar -q 1 5                     # Run queue length and load averages

# --- Tracing and profiling ---
# strace -p PID                  # Trace system calls of running process
# strace -c command              # Summarize system calls made by a command
# strace -e trace=open,read command    # Trace only specific syscalls
# perf top                       # Real-time function-level CPU profiling
# perf stat command              # Performance counters for a command
# perf record -g command         # Record profile with call graphs
# perf report                    # Analyze recorded profile

# --- Quick health check ---
# uptime                         # Load averages (1, 5, 15 min)
# dmesg -T | tail -20            # Recent kernel errors
# free -h                        # Memory pressure
# df -h                          # Disk space
# iostat -xz 1 1                 # Disk I/O snapshot
# ss -tuln                       # Listening ports
