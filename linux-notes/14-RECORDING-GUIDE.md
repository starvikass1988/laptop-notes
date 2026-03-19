# Recording Guide: File 14 — Environment Variables and Shell Configuration

## Time Estimate: 40-50 minutes

---

## Pre-Recording Checklist

- [ ] Fresh terminal with default `.bashrc` (or a backup ready)
- [ ] No custom aliases pre-configured (we build them live)
- [ ] Git installed (for the git-branch-in-prompt demo)
- [ ] A git repository ready to demo the prompt with branch name
- [ ] Terminal font size 18+

---

## Segment 1: Introduction and Office Noticeboard Analogy (3-4 minutes)

**What to explain:**
- Environment variables are "settings" that every program can read
- The three levels: system (building), user (department), shell (your desk)
- The `export` concept: photocopying your sticky note for your errands

**Key moment:** Run `env | head -20` to show how many variables are already set — "Your system has dozens of settings you didn't even know about."

---

## Segment 2: Viewing and Setting Variables (10-12 minutes)

**What to show:**
1. `echo $HOME`, `echo $USER`, `echo $SHELL`, `echo $PATH`
2. `env | wc -l` — show how many environment variables exist
3. Set a shell variable: `MY_VAR="hello"`
4. `echo $MY_VAR` — works in current shell
5. `bash -c 'echo $MY_VAR'` — EMPTY in child process!
6. `export MY_VAR` — now export it
7. `bash -c 'echo $MY_VAR'` — works in child!
8. `unset MY_VAR` — clean up

**Key moments:**
- The child process demo (steps 4-7) is THE critical teaching moment
- Pause and explain: "This is why your script can't see variables you set in the terminal"
- Show what happens with `WRONG=no spaces allowed` (unquoted spaces)

---

## Segment 3: The PATH Variable Deep Dive (8-10 minutes)

**What to show:**
1. `echo $PATH` — show the colon-separated list
2. `echo $PATH | tr ':' '\n'` — much easier to read
3. `which python3` — how PATH resolves commands
4. `type -a ls` — show alias AND binary location
5. Create `~/bin/hello` script, make executable
6. Try `hello` — "command not found"
7. `export PATH="$HOME/bin:$PATH"`
8. Try `hello` — now it works!
9. Explain beginning vs end of PATH (priority)

**Key moments:**
- The "command not found → add to PATH → works" flow is very satisfying
- Explain that PATH order matters — first match wins
- Relate to real scenarios: installing Node.js, Go, Python via version managers

---

## Segment 4: Shell Startup Files (8-10 minutes)

**What to show:**
1. Show the mermaid flowchart from the lesson
2. `echo $0` — check if login or non-login shell
3. `cat ~/.bashrc` — walk through what's already there
4. `cat ~/.profile` — show login-time settings
5. `ls /etc/profile.d/` — show system-wide drop-in scripts
6. Edit `.bashrc` — add an alias
7. Show that the alias doesn't work yet
8. `source ~/.bashrc` — now it works
9. Open a NEW terminal tab — it also works (loaded automatically)

**Key moments:**
- Login vs non-login distinction — use the SSH example
- The `source` command — "applying your changes without opening a new terminal"
- Show the common pattern: `.bash_profile` sources `.bashrc`

---

## Segment 5: Aliases (7-8 minutes)

**What to show:**
1. Create aliases live: `alias ll='ls -alh'`
2. `ll` — show it working
3. `type ll` — show what it expands to
4. `alias gs='git status'` — git shortcut
5. Show the backslash escape: `\ls` bypasses the alias
6. Create `~/.bash_aliases` file with a collection of useful aliases
7. Source it from `.bashrc`
8. Show the complete DevOps alias collection from the lesson

**Key moments:**
- Emphasize that aliases without `.bashrc` are TEMPORARY
- The `rm='rm -i'` safety alias — explain why this is good practice
- Docker and Kubernetes aliases save massive amounts of typing

---

## Segment 6: Shell Functions and Custom Prompt (7-8 minutes)

**What to show:**
1. The `mkcd` function — create and enter directory
2. The `extract` function — universal archive extractor
3. Custom PS1 prompt:
   - Basic: `export PS1='\u@\h:\w\$ '`
   - Colored: add color codes
   - With git branch: `parse_git_branch` function
4. `cd` into a git repo and show the branch in the prompt

**Key moments:**
- Functions vs aliases: "aliases are simple text replacement, functions can take arguments"
- The git branch in prompt is a "wow" moment for developers
- Show what happens when PS1 is broken (garbled terminal) and how to fix it

---

## Segment 7: Practical DevOps Setup (5-7 minutes)

**What to show:**
1. Walk through the complete server setup script from Section 8
2. Explain `.env` files for application secrets
3. Show the `loadenv` function
4. Demonstrate: `set -a && source .env && set +a`
5. Stress: NEVER put secrets in `.bashrc` — use `.env` files

**Key moments:**
- Security emphasis: `.env` files should be in `.gitignore`
- The `set -a` trick for auto-exporting `.env` contents
- Real-world: how Node.js apps read `process.env.DB_HOST`

---

## Segment 8: Wrap-Up (2-3 minutes)

**What to explain:**
- Recap: variables, PATH, startup files, aliases, functions
- "Your shell is your workshop — customize it to work the way YOU work"
- Preview: File 15 is a hands-on lab combining text processing with pipes

**What to show:**
- Quick demo: open a fresh terminal with all customizations loaded
- Show the prompt with git branch, use a few aliases

---

## Common Mistakes to Address During Recording

1. Forgetting quotes: `export VAR=hello world` vs `export VAR="hello world"`
2. Spaces around `=`: `VAR = value` fails — no spaces allowed
3. Editing `.bashrc` but forgetting to `source` it
4. Setting variables in a script and expecting them in the parent shell
5. Adding to PATH with `PATH="/new"` (OVERWRITES entire PATH!) vs `PATH="/new:$PATH"`

---

## B-Roll / Overlay Suggestions

- The mermaid flowchart of shell startup files
- Side-by-side: parent shell vs child shell showing variable visibility
- Before/after of a customized prompt
- Split screen: `.bashrc` file on left, terminal using the aliases on right
