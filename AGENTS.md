# Rules for AI agents working in this repository

This repository is the extension store for the NOKK dock launcher.

- A NOKK launcher extension is a folder `extensions/<name>/` with an `extension.json` manifest and one script: `.ps1`, `.bat`, `.cmd`, `.exe`, or `.py`.
- The manifest has `title`, `description`, `version`, and `commands`. Each command has `name`, `title`, `description`, and `keywords`.
- To add an extension: create `extensions/<name>/`, add `extension.json` and the script, then add an entry to `index.json` with `name`, `title`, `description`, `version`, `author`, `path`, and `files`.
- Use a unique `name`. Set `path` to `extensions/<name>`. List the exact file names in `files`.
- Test the extension locally in the launcher before you commit.
- Bump the `version` in `extension.json` and `index.json` when you change an extension.
- Do not touch other extensions.
- Never put secrets or keys in this repository.
- Scripts run as the user with no sandbox. Be careful with commands and file changes.
