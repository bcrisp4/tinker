# Worktrees and saved sessions

**Use a new worktree for parallel work.** A worktree gives Pi a separate checkout and index. The branches, Git configuration, credentials and machine are shared. [Direct access](security-model.md) can change other files.

## Start

Choose a trusted project or click the plus beside a project in the sidebar. Type your first message. Review the workspace below it. Return or Send Direct creates the session and starts Pi. Shift-Return adds a line. Choosing a folder or typing alone does not create a worktree, run setup or launch Pi.

| Choice | Behaviour |
|---|---|
| New worktree | Starts from a committed revision. Local edits, ignored files, secrets and dependencies stay behind. |
| Current checkout | Uses the folder as it is, including your local edits. |
| Existing worktree | Uses a registered checkout. Sessions there share files. Tinker won't remove a borrowed worktree. |
| Folder without Git | Works in place. Git review requires a starting commit. |

Pick the repository root. Tinker uses the locally recorded `origin/HEAD` when available, then tries `main`, `master` and the current branch. No fetch is performed. Open the workspace control below the composer to select another local or remote-tracking branch for stacked work. Review the suggested branch name or type your own.

Settings controls the default folder (`~/.tinker/worktrees`) and branch prefix (`tinker/`). The same workspace control holds per-project overrides. Each project has its own subfolder. A setup command runs via `/bin/zsh -c` in the new checkout before Pi starts. Leave it empty to skip setup. Check its output before retrying a failure. A retry runs the entire command again. After a failure, check the retained draft and send it when ready.

## Names

Tinker extracts a short title from the first message locally. New branches and worktree folders use that title. Repeated names get a suffix when the branch already exists. Check the branch preview before sending, especially if a prompt includes sensitive information. Branch names can become public when pushed.

Right-click a session in the sidebar and choose Rename. Type in the row, press Return to save or Escape to cancel. The pencil beside the chat title opens the same editor.

Choose Regenerate Name from the same menu to replace the title immediately using the latest prompt. Both actions change only the chat title. The branch, workspace path and Pi history stay the same. Naming runs locally without a model request.

## Review and finish

Session compares the files on disk to the original commit, including subsequent commits. Working lists staged changes against HEAD and unstaged changes against the index separately. Both include untracked files outside ignore rules. Select a file for a unified diff. Binary files get a Git notice. Previews stop at 512 KiB. Changes refresh after a turn or on request.

Switch sessions while Pi works. Closing the window leaves the app running. Quit asks before stopping active work. A command already started by Pi can outlive the app.

Use the session menu to open the worktree in an editor, Finder or Terminal, or copy the branch or path. Commit, push and PR creation use your usual Git tools, manually or through Pi. Tinker does not automatically integrate changes into another checkout.

## Resume and clean up

- Close disconnects an idle session. Select it again to continue. Relaunch opens the newest active session. Reading a transcript never resends a prompt. A missing folder, changed branch or mismatched Pi history blocks further work. Restore the original or start a new session. Check interrupted work on disk before continuing.
- Manage Session lets you archive the conversation or delete the chat and Pi history. A retained worktree can be restored from Archived sessions. An archive whose worktree was removed is read-only.
- Removal is opt-in for a clean Tinker-created worktree. Changes, ignored files, another saved session using the folder or a changed checkout block it. Branch deletion is separate and requires the commits to be merged into the project checkout. No force removal is used.

The SQLite database at `~/.tinker/sessions.sqlite` stores transcripts, setup commands, the tail of setup output and workspace associations. Pi stores its native histories under `~/.tinker/history/`. Both can contain sensitive text and tool output. Keep secrets out of prompts and setup commands. Deleting a chat cannot retract data sent to a provider or erase backups.
