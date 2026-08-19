# Module 03 - Ansible Configuration Management

## What is Ansible?

Ansible is an agentless automation tool that manages infrastructure through SSH.
Unlike Puppet or Chef, Ansible does not require an agent installed on target
machines -- it pushes configuration over SSH, making it simpler to adopt.

## What This Module Covers

```
03-ansible/
  ansible.cfg              # Project-level Ansible configuration
  vault-example.yml        # How to manage secrets with Ansible Vault
  inventory/
    hosts.yml              # Inventory of managed hosts (YAML format)
  group_vars/
    all.yml                # Variables applied to every host
    webservers.yml          # Variables applied only to webservers group
  playbooks/
    setup-webserver.yml     # Install and configure Nginx
    setup-monitoring.yml    # Install Prometheus node_exporter
    security-hardening.yml  # Harden SSH, firewall, audit logging
  roles/
    common/                 # Reusable role applied to all servers
      tasks/main.yml
      handlers/main.yml
      defaults/main.yml
      templates/ntp.conf.j2
```

## Key Concepts

### Idempotency

Every task in Ansible is designed to be run multiple times without changing the
result beyond the first application. If a package is already installed, Ansible
skips it. If a config file already has the correct content, Ansible leaves it
alone. This makes it safe to re-run playbooks at any time.

### Inventory

The inventory defines *what* you manage -- groups of hosts, their addresses,
and variables. YAML inventory (shown here) is preferred over INI for complex
environments because it supports nested data structures.

### Playbooks

Playbooks define *what to do* on those hosts. They are ordered lists of plays,
each targeting a host group and running a series of tasks.

### Roles

Roles are the primary way to organize reusable automation. A role packages
tasks, handlers, templates, files, and default variables into a single
redistributable unit. The `common` role in this module demonstrates the
standard directory layout.

### Vault

Ansible Vault encrypts sensitive data (passwords, API keys, certificates) so
you can store them safely in version control. See `vault-example.yml` for
usage patterns.

## How to Use This Module

### Prerequisites

```bash
# Install Ansible (RHEL/Fedora)
sudo dnf install ansible-core

# Install Ansible (Ubuntu/Debian)
sudo apt install ansible

# Verify installation
ansible --version
```

### Running Playbooks

```bash
# Dry run -- shows what would change without making changes
ansible-playbook -i inventory/hosts.yml playbooks/setup-webserver.yml --check --diff

# Apply the webserver playbook
ansible-playbook -i inventory/hosts.yml playbooks/setup-webserver.yml

# Run only tasks tagged "nginx-config"
ansible-playbook -i inventory/hosts.yml playbooks/setup-webserver.yml --tags nginx-config

# Run the common role against all hosts
ansible-playbook -i inventory/hosts.yml playbooks/setup-webserver.yml --tags common

# Use vault-encrypted variables
ansible-playbook -i inventory/hosts.yml playbooks/setup-webserver.yml --ask-vault-pass
```

### Testing Strategy

1. **Syntax check** -- `ansible-playbook --syntax-check playbook.yml`
2. **Dry run** -- `ansible-playbook --check --diff playbook.yml`
3. **Linting** -- `ansible-lint playbook.yml` (install via pip)
4. **Molecule** -- Full integration testing with containers (advanced)

## Enterprise Patterns Demonstrated

| Pattern | Where |
|---|---|
| Role-based organization | `roles/common/` |
| Variable precedence | `group_vars/`, `defaults/`, inventory vars |
| Secret management | `vault-example.yml` |
| Idempotent tasks | Every task uses state-based modules |
| Selective execution | Tags on every play and task |
| Error handling | `block/rescue/always` in webserver playbook |
| Handler-driven restarts | Handlers notify pattern throughout |
| SSH hardening | `security-hardening.yml` |
