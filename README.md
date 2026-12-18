# AI Terminal Bridge

**Your AI chat can write the script. Now it can see what happened.**

AI Terminal Bridge connects the Claude chat in your browser to PowerShell on your Windows PC. You type a goal, the AI writes a script, the bridge checks and runs it, and the real output goes back to the chat. The AI reads it and decides the next step.

> **Status: early preview.** Use it for experiments, on files you can afford to lose.

## The problem

Using a chat AI to fix something on your PC usually looks like this:

1. Ask a question
2. Copy the script
3. Paste it into PowerShell
4. Copy the error
5. Paste it back into the chat
6. Repeat, many times

The AI cannot see your machine, so it guesses. You become the messenger.

**AI Terminal Bridge does the carrying for you.**

## Why now

AI is moving from *answering* to *doing*. Agents that run commands and learn from the results are one of the most talked-about directions in software. This project is a small, readable, local take on that idea for people who already work in a browser chat.

## How it works

```
You type a goal at  bridge>
        ↓
The goal is sent to the Claude chat
        ↓
The AI replies with a PowerShell script
        ↓
A rule-based scanner checks the risk
        ↓
The script is shown to you, then run or blocked
        ↓
Real output goes back to the chat  →  next step
```

## Use cases

- **Check your setup:** "Is Python installed? Which version?"
- **Find the cause of an error:** let the AI inspect the real message instead of guessing
- **Project chores:** list files, check dependencies, create small files in the workspace
- **Learning PowerShell:** read every script before it runs, and see what it prints

## Safety features

| Feature | What it does |
|---|---|
| Risk levels | Low runs automatically, medium asks you (unless auto mode is on), high is blocked |
| Visible scripts | Every script is printed before it runs |
| Stop control | `/stop` halts the loop before the next step |
| Step limit | The loop does not run forever (default: 5 steps) |
| Secret redaction | Masks common patterns such as `api_key=` and `token=` |
| Audit log | Records each step on your PC |

## Please read before using

- **This tool runs AI-written code on your computer.** It is not a sandbox. Scripts run with your user permissions.
- The risk scanner is pattern-based. **It can be bypassed** and can miss dangerous commands.
- Script output is sent to your AI chat. Redaction is best-effort, so keep private data away from it.
- Text read from files or websites could try to steer the AI (prompt injection).
- The local server listens only on `127.0.0.1`, but currently uses a fixed token.
- This is an independent project, not affiliated with or endorsed by Anthropic. Check the terms of your AI service before automating its website.

## Requirements

- Windows 10 or 11
- Brave browser (Chrome and Edge are not fully tested)
- A Claude.ai account

## Install

1. Download `AI-Terminal-Bridge-Setup.exe` from the Releases page.
2. Run it. No admin rights are needed. The app is unsigned, so Windows SmartScreen may show a warning.
3. On the last screen, keep the extension setup wizard ticked.
4. Follow the wizard: turn on Developer mode, click **Load unpacked**, and select the extension folder.
5. Open one new Claude chat tab and refresh it.
6. Open a new PowerShell window and run:

```powershell
bridge
```

## Commands

| Command | Action |
|---|---|
| `/stop` | Stop the loop |
| `/go` | Allow the loop again |
| `/steps N` | Set the step limit |
| `/auto on` / `/auto off` | Auto-approve medium-risk scripts |
| `/exit` | Quit |

## Roadmap

- Random per-install token
- Stronger permission checks
- Support for more AI chat sites
- Saving non-PowerShell files safely
- Signed installer

---

Made by **Oviora**
