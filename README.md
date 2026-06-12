# claude-code-statusline

A single-file, dependency-light statusline for [Claude Code](https://claude.com/claude-code) that shows everything at a glance:

```
 user@host  │   ~/projects/app  │   main  │  ✻ Fable 5  high  │  ━━━━━━━━ 6% 56k/1M  │  5h 7% · 2h51m   7d 8% · 1d7h
```

## Features

- **user@host + cwd** — `~`-shortened working directory
- **git branch** — shown only inside a repository
- **model + effort** — current model name and reasoning effort level
- **context window bar** — continuous two-tone bar, bold percentage, compact token counts (`56k/1M`), color-coded green → amber → red at 50% / 80%
- **plan usage** — the same 5-hour and weekly rate-limit percentages shown in the claude.ai UI and `/usage`, each with a compact time-until-reset (`· 2h51m`). Appears for Pro/Max subscribers after the first API response in a session; hidden otherwise
- **caveman badge** — shows the active mode of the [caveman plugin](https://github.com/anthropics/claude-code) flag file if present (harmless to ignore)

Design notes:

- Mid-tone 256-color palette — readable on both dark and light terminal backgrounds
- Dim labels, bold colored values — information hierarchy instead of a wall of one color
- Degrades gracefully: every segment drops out silently when its data is absent

## Requirements

- `bash`, plus `jq` **or** `python3` for JSON parsing
- A [Nerd Font](https://www.nerdfonts.com/) for the user/folder/branch/gauge icons (everything else is plain Unicode)

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/vamsi-podipireddi/claude-code-statusline/main/statusline-command.sh \
  -o ~/.claude/statusline-command.sh
chmod +x ~/.claude/statusline-command.sh
```

Then add to `~/.claude/settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "bash \"$HOME/.claude/statusline-command.sh\""
  }
}
```

Open a new Claude Code session and the statusline appears at the bottom.

## Test without Claude Code

The script reads the statusline JSON payload from stdin, so you can preview it directly:

```bash
echo '{
  "model": {"display_name": "Fable 5"},
  "effort": {"level": "high"},
  "context_window": {"used_percentage": 42.7, "total_input_tokens": 85432, "context_window_size": 200000},
  "rate_limits": {
    "five_hour": {"used_percentage": 23.4, "resets_at": '"$(($(date +%s)+7800))"'},
    "seven_day": {"used_percentage": 67.8, "resets_at": '"$(($(date +%s)+274000))"'}
  }
}' | bash ~/.claude/statusline-command.sh; echo
```

## Customize

All colors live in the palette block at the top of the script (256-color ANSI). Segments are assembled at the bottom — comment out a line to drop a segment, reorder lines to rearrange.

## License

MIT
