---
name: interactive-shells
description: Use when running interactive or blocking tools (gdb, pdb, REPL, GUI apps) that would freeze the shell - provides tmux isolation pattern
---

# Interactive Shells with tmux

Run blocking/interactive tools inside tmux to avoid freezing the shell.

## Core Pattern

```bash
tmux new-session -d -s agent_<name> '<command>'
tmux send-keys -t agent_<name> '<input>' C-m
tmux capture-pane -t agent_<name> -p -S -100
```

## Rules

- **Always** run blocking tools inside tmux
- Prefix sessions with `agent_` — never touch user sessions
- Use `send-keys` + `capture-pane`, not direct stdin/stdout
- If execution stalls (waiting for input), return control to the user
- Do **not** kill sessions unless the user explicitly asks

## Quick Reference

### gdb

```bash
tmux new-session -d -s agent_gdb 'gdb -q ./a.out'
tmux send-keys -t agent_gdb 'break main' C-m
tmux send-keys -t agent_gdb 'run' C-m
tmux capture-pane -t agent_gdb -p -S -200
```

| Command | Description |
|---------|-------------|
| `break <func/file:line>` | Set breakpoint |
| `run` | Run from start |
| `continue` / `c` | Continue after stop |
| `step` / `s` | Step into |
| `next` / `n` | Step over |
| `backtrace` / `bt` | Show call stack |
| `print <expr>` | Print value |

### pdb

```bash
tmux new-session -d -s agent_pdb 'python -m pdb script.py'
tmux send-keys -t agent_pdb 'b main' C-m
tmux send-keys -t agent_pdb 'c' C-m
tmux capture-pane -t agent_pdb -p -S -200
```

| Command | Description |
|---------|-------------|
| `b <line/func>` | Set breakpoint |
| `c` | Continue |
| `n` / `s` | Step over / into |
| `l` | List source |
| `p <expr>` | Print value |
| `bt` | Stack trace |

### GUI Apps

```bash
tmux new-session -d -s agent_gui 'xeyes'
tmux capture-pane -t agent_gui -p -S -200
```

GUI may not produce terminal output. If execution stalls, return control to the user.
