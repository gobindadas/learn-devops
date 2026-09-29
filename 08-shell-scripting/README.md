# Shell Scripting for DevOps

## Why Shell Scripting Matters

Shell scripting is the backbone of DevOps automation. Every Linux server, CI/CD pipeline,
container entrypoint, and infrastructure provisioning workflow relies on shell scripts at
some level. Mastering shell scripting allows you to:

- **Automate repetitive tasks** -- deployments, backups, log rotation, health checks
- **Glue tools together** -- connect CLI tools, APIs, and system utilities into workflows
- **Troubleshoot production systems** -- quickly diagnose issues on remote servers where
  only a terminal is available
- **Write infrastructure code** -- Dockerfiles, CI/CD pipelines, and cloud-init scripts
  all use shell commands extensively

## What This Directory Contains

| File | Description |
|------|-------------|
| `01-basics.sh` | Shell scripting fundamentals: variables, loops, conditionals, functions, string manipulation |
| `02-enterprise-patterns.sh` | Production-grade patterns: error handling, logging, argument parsing, lock files, retry logic |
| `03-system-health-check.sh` | Comprehensive system health check script with formatted reporting |
| `04-log-analyzer.sh` | Log analysis script for parsing access logs and detecting anomalies |
| `05-backup-script.sh` | Enterprise backup script with rotation, compression, S3 upload, and notifications |

## Prerequisites

- A Linux or macOS terminal (WSL works on Windows)
- Bash 4.0 or later (`bash --version` to check)
- Basic comfort with the command line (navigating directories, editing files)
- A text editor (vim, nano, VS Code)

## Learning Path

Work through the scripts in order:

1. **Start with basics** -- Run `01-basics.sh` and read through each section. Modify the
   examples and re-run to build intuition.

2. **Learn enterprise patterns** -- Study `02-enterprise-patterns.sh` to understand how
   production scripts differ from quick one-offs. These patterns prevent outages.

3. **Study real-world scripts** -- The health check, log analyzer, and backup scripts show
   how the basics and patterns combine into useful tools.

4. **Practice** -- Write your own scripts. Automate something you do manually today.

## Shell Scripting Best Practices

Every script in this directory follows these conventions:

```bash
#!/usr/bin/env bash
set -euo pipefail
```

- `set -e` -- Exit immediately if a command fails
- `set -u` -- Treat unset variables as errors
- `set -o pipefail` -- Catch failures in piped commands
- Always quote variables: `"${var}"` not `$var`
- Use `[[ ]]` for conditionals instead of `[ ]`
- Use `$(command)` instead of backticks for command substitution
- Run `shellcheck` on your scripts before committing

## Recommended Tools

- [ShellCheck](https://www.shellcheck.net/) -- Static analysis for shell scripts
- [shfmt](https://github.com/mvdan/sh) -- Shell script formatter
- [bash-completion](https://github.com/scop/bash-completion) -- Tab completion for bash
- [explainshell.com](https://explainshell.com/) -- Paste a command to see what each part does

## Further Reading

- [GNU Bash Manual](https://www.gnu.org/software/bash/manual/)
- [Google Shell Style Guide](https://google.github.io/styleguide/shellguide.html)
- [Bash Pitfalls](https://mywiki.wooledge.org/BashPitfalls)
- The `man bash` page on your system
