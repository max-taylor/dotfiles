# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Setup and Installation

This is a personal dotfiles repository for configuring development tools. To install:

```bash
./setup.sh
```

The setup script creates symlinks for all configurations to their expected locations in the home directory.

## Architecture Overview

### Neovim Configuration
- **Base**: LazyVim distribution; extras enabled in `nvim/lazyvim.json`, overrides one file per plugin
- **Plugin Management**: Uses Lazy.nvim for plugin management
- **Structure**:
  - `nvim/init.lua` - Main entry point, loads config and plugins
  - `nvim/lua/config/` - Core configuration (settings, remaps, commands)
  - `nvim/lua/plugins/` - Individual plugin configurations as separate files
- **LSP Setup**: LazyVim defaults plus language extras; Mason installs servers
- **Key Features**: snacks.nvim picker for fuzzy finding, conform.nvim for formatting, molten-nvim for running `# %%` Python cells against a Jupyter kernel
- **Hack:** molten-nvim tracks its `main` branch (`version = false`) because its `snacks.nvim` image provider is unreleased (last release v1.9.2). The released `image.nvim` provider misplaces images on redraw (molten issues #346, #322). That same commit broke auto-opening the output float for finished cells (molten issue #321), so `molten.lua` opens it from its own CursorMoved autocmd. Remove that workaround once #321 is fixed. If images or molten break after an update, the rollback steps are in the comment at the top of `nvim/lua/plugins/molten.lua`. Molten is a remote plugin: re-run `:UpdateRemotePlugins` after updating it, from a `.py` buffer (molten lazy-loads on `ft = "python"`, and an unloaded remote plugin is silently dropped from the manifest); its Python host is the venv at `~/.virtualenvs/neovim`.

### Terminal Configuration (Ghostty)
- **Main Config**: `ghostty/config`

### Configuration Structure
- **Git**: `.gitconfig` symlinked from `git/`
- **Zsh**: `.zshrc` symlinked from `zsh/`
- **Tmux**: `.tmux.conf` symlinked from `tmux/` with TPM plugin manager
  - Window names come from `automatic-rename-format`: `<folder, max 10 chars…> (<program>)`.
  - **Hack:** Claude Code's binary lives at `~/.local/share/claude/versions/<version>`, so tmux sees its process name as e.g. `2.1.309`. Any `X.Y.Z` process name is mapped to `claude` by regex. If Claude tabs start showing a version, a different name, or another tool shows as `claude`, this is why. Check with `tmux list-panes -a -F '#{pane_current_command}'`.
- **Keyboard**: Corne keyboard layout in `keyboard/corne.vil`

### Claude Code Configuration
- `.claude/` is symlinked into `~/.claude/` by `setup.sh` (`claude.md`, `rules/`, `output-styles/`, `settings.json`, `skills/*`)
- **Communication rules live in `.claude/output-styles/terse.md`**, not `claude.md`. They are loaded into the system prompt, and Claude Code adds its own per-turn reminder that the style is active, so there is no separate summary hook to keep in sync.

## Development Commands

### Setup and Installation
- Initial setup: `./setup.sh` - Creates symlinks for all configurations
- Symlinks bash scripts to `/usr/local/bin/` for global access

### Workflow Scripts (Available globally after setup)
- `claude-feature "task description"` - Create feature branch with git worktree and start Claude Code
  - Options: `-b` (base branch), `-n` (no Claude), `-c` (Claude args), `-p` (branch prefix)
  - Creates worktree in parent directory with naming pattern: `repo-name-branch-name`
  - Generates `.claude-prompt.md` with task context and implementation guide
- `restart-claude` - Kill and restart Claude Code process
- `delete_node_modules` - Recursively find and delete node_modules directories
- `kill_port <port>` - Kill process running on specified port

### Neovim
- Launch with: `nvim`
- Plugin management: `:Lazy` (view/update plugins)
- LSP management: `:Mason` (install language servers)
- Dependencies: Requires `git`, `make`, `ripgrep`, and a Nerd Font

### Configuration Updates
- Modify files in this repo, changes are reflected immediately via symlinks
- Re-run `./setup.sh` if adding new configuration files

## Key Customizations

### Neovim Keybindings
- `Ctrl+s` - Save file (normal and insert mode)
- `Ctrl+q` - Close window
- `x{j,k,h,l}` - Diagnostic navigation and code actions
- `Ctrl+l` - Accept Copilot suggestions (insert mode)

### Plugin Highlights
- **snacks.nvim picker**: File finding and grep scoped to cwd
- **LSP**: Comprehensive setup with formatting, completion, and diagnostics
- **Auto-save**: Configured for automatic file saving
- **Conform**: Code formatting with stylua (Lua) and prettierd (JS/TS)

## File Organization
- Keep plugin configurations in separate files under `nvim/lua/plugins/`
- Configuration modules in `nvim/lua/config/`
- Terminal modules in `terminal/`
- Use existing patterns when adding new configurations