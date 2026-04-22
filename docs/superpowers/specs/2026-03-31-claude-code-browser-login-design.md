# Claude Code CLI Authentication Design

**Date:** 2026-03-31  
**Status:** Approved  
**Scope:** Replace Claude API key auth in chat panel with Claude Code CLI subprocess

---

## Problem

The current `ClaudeService` requires the user to manually paste an Anthropic API key. The goal is to replace this with browser-based login — using Claude Code's existing authenticated session instead.

---

## Approach

Spawn the `claude` CLI as a subprocess per message. Claude Code handles all authentication via its own browser-based OAuth (run once via `claude login`). The Flutter app never manages credentials directly.

---

## Architecture

Replace `ClaudeService` with a new `ClaudeCodeService` implementing the existing `AiService` interface. No changes to `GeminiService`, `AiService` interface contract, or `ChatPanel` structure beyond the connect prompt for Claude.

**Data flow:**
```
ChatPanel → ClaudeCodeService.sendMessage()
         → Process.run("claude", ["--print", "-p", message, "--system", context])
         → stdout → reply string
```

---

## Components

### `ClaudeCodeService` (replaces `ClaudeService`)

**Auth detection (`isAuthenticated`):**
1. Run `claude --version` — if not found, return false
2. Run `claude --print -p "ping" --system ""` with a 10s timeout — success = authenticated, auth error in stderr = not logged in
3. Cache the result; re-check only on explicit retry

**Sending messages (`sendMessage`):**
- Command: `claude --print -p "<userMessage>" --system "<systemContext + history>"`
- History: prepend prior turns as formatted text appended to the system context string (no external file)
- Timeout: 30 seconds; kill process on timeout
- On non-zero exit: throw with stderr content
- On empty stdout: throw "No response from Claude"

**Windows fallback:** Try `claude` first, then `claude.cmd`

**No-op methods:** `saveApiKey`, `clearApiKey`, `openApiKeyPage` — Claude Code manages its own session

### `ChatPanel` — Claude connect prompt changes

Replace the API key dialog with:
- Message: *"Claude Code not found or not logged in."*
- Button **"Login"**: runs `Process.run("claude", ["login"])` which opens the browser
- Button **"Retry"**: re-runs auth detection and refreshes state

Disconnect button (`logout` icon) becomes a no-op / hidden for Claude — session is managed externally.

---

## Error Handling

| Scenario | Behavior |
|---|---|
| `claude` not in PATH | `isAuthenticated` → false; show connect prompt |
| Session expired / not logged in | Detect "authentication" / "login" in stderr; show connect prompt |
| Timeout > 30s | Kill process; show error bubble in chat |
| Non-zero exit code | Show stderr content as error bubble |
| Empty stdout | Show "No response" error bubble |

---

## Out of Scope

- Changes to `GeminiService` or its API key flow
- MCP / server mode integration
- Mobile platforms (Android/iOS)
- Multi-turn native conversation support in Claude Code CLI (handled via system context injection)
