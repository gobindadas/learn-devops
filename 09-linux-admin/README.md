# Linux Administration Essentials for DevOps

## Why Linux Administration Matters

The vast majority of production servers, containers, and cloud instances run Linux.
A DevOps engineer who cannot navigate, troubleshoot, and harden a Linux system is
operating blind. These skills form the foundation that every higher-level tool --
Kubernetes, Terraform, Ansible, CI/CD pipelines -- ultimately depends on.

## What This Directory Contains

| File / Directory | Description |
|---|---|
| `commands-cheatsheet.sh` | Essential Linux commands organized by category with explanations |
| `systemd/myapp.service` | Custom systemd service unit file with annotated directives |
| `systemd/myapp-backup.timer` | Systemd timer (modern alternative to cron) |
| `systemd/myapp-backup.service` | Oneshot service triggered by the timer |
| `performance/troubleshooting-guide.sh` | Performance troubleshooting using the USE method |

## Key Topics

### 1. File System and Storage
- Directory hierarchy (FHS), permissions, ownership, ACLs
- Logical Volume Manager (LVM) for flexible disk management
- File system types (ext4, xfs) and mount options

### 2. Process and Service Management
- Systemd: units, targets, dependencies, timers
- Process signals, priorities, cgroups
- Resource limits (ulimits, cgroup v2)

### 3. Networking
- IP addressing, routing, firewall (firewalld / nftables / iptables)
- DNS resolution, network troubleshooting
- tcpdump and packet analysis

### 4. Security
- SELinux: modes, contexts, booleans, troubleshooting
- Firewall configuration
- SSH hardening, key-based authentication
- Audit framework (auditd)

### 5. User and Access Management
- Users, groups, sudoers
- PAM (Pluggable Authentication Modules)
- SSSD / LDAP integration in enterprise environments

### 6. Package Management
- RPM-based: yum / dnf (RHEL, CentOS, Fedora)
- DEB-based: apt / dpkg (Ubuntu, Debian)
- Repositories, GPG keys, versioning

### 7. Performance Analysis
- The USE method: Utilization, Saturation, Errors
- CPU, memory, disk I/O, and network diagnostics
- Tools: vmstat, iostat, sar, perf, strace

## Recommended Learning Path

1. Start with `commands-cheatsheet.sh` to build a working vocabulary of commands.
2. Study the systemd unit files to understand service management.
3. Work through `performance/troubleshooting-guide.sh` to learn structured diagnosis.
4. Practice on a disposable VM (Vagrant, cloud free-tier, or a container).

## References

- [Red Hat System Administration Guide](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/)
- [Linux Performance by Brendan Gregg](https://www.brendangregg.com/linuxperf.html)
- [systemd Documentation](https://www.freedesktop.org/software/systemd/man/)
- [The Linux Command Line (free book)](https://linuxcommand.org/tlcl.php)
- [RHCSA / RHCE Certification Objectives](https://www.redhat.com/en/services/training-and-certification)
