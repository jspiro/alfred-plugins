# Unindexed

An Alfred workflow that finds the files Spotlight leaves out.

Spotlight does not index dot-prefixed folders such as `~/.config` and `~/.ssh`, and leaves most of `~/Library` and Homebrew's folders out of file search. Alfred's file search relies on Spotlight, so it cannot find them either. Unindexed searches them by path, using `fd` and a saved list of files.

![The fallback search in Alfred](images/about/fallback.png)

## Why install it

- **A fallback for every search.** Registered as a Fallback Search, it takes over when Alfred finds nothing: press Enter and the same words are searched across every file. Once the file list has been built, this is as fast as a normal search, so you rarely notice the fallback is in use. You only need to rebuild the list by hand when a file you expect is missing.
- **Configuration files.** Find anything under `~/.config`, `~/.ssh`, `/opt/homebrew/etc` or `/private/etc` by typing part of its path.
- **`~/Library`.** Find an app's preferences, caches, containers or launch agents without browsing for them.

## Usage

### As a fallback search

This is the most convenient way to use the workflow. Set it up once:

1. Open Alfred Preferences and go to Features → Default Results.
2. Click "Setup fallback results" at the bottom.
3. Click +, then choose Workflow Trigger → "Search everywhere with Unindexed".
4. Drag it to the top of the list to make it the first fallback.

Then type anything in Alfred. When Alfred has no results of its own, the fallback appears:

| Key | Result |
|---|---|
| Enter | Search files and folders |
| ⌘ Enter | Search files only |
| ⌥ Enter | Search folders only |

The ⌘ and ⌥ variants are part of this workflow, not a standard Alfred feature. Alfred shows what each does when you hold the key.

### Keywords

| Keyword | Searches | Source |
|---|---|---|
| `everywhere` | Every file in your home folder, apps and other non-system folders | Saved file list |
| `lib` | Every file in `~/Library` | Saved file list |
| `dot` | Dot-prefixed files and folders at the top of your home folder, and everything inside them | The disk, on every search |
| `everywhere-refresh` | Nothing: rebuilds the saved file list now, showing progress | |
| `everywhere-list` | Nothing: reveals the saved file list in Finder | |

Type a keyword followed by one or more words. Every word must appear somewhere in the path (case-insensitive). The shortest paths come first, up to 40 results, so add words to narrow a broad search.

- Add `-d` to show only folders, or `-f` to show only files: `lib launchagents -d`. Apps count as folders.

  ![Searching ~/Library for folders](images/about/library.png)
- Enter opens the file or folder. ⌘ Enter reveals it in Finder.
- Tab shows the result in Alfred's own file navigation, where all of Alfred's file shortcuts work.
- Alfred's file actions work on the results.

`dot` does not find hidden files inside visible folders such as `~/Documents`; `everywhere` does.

### The saved file list

The fallback search, `everywhere` and `lib` search a list of paths instead of walking the disk on every keystroke. Walking takes several seconds; searching the list takes a fraction of one.

- **Folders:** by default `~`, `/Applications`, `/Library`, `/opt`, `/usr/local`, `/private/etc` and `/Users/Shared`. `/opt` and `/usr/local` are where Homebrew installs, at `/opt/homebrew` on Apple silicon and `/usr/local` on Intel, so its files and configuration are included. macOS system folders are left out. Each folder is searched on its own volume only, so external disks and network mounts are left out unless you add their folder to the list. Change the list under "Everywhere Folders" in the workflow's configuration; `lib` needs `~` to stay in it.
- **First use:** the first search shows "Building the file list…" and switches to results when the list is ready. That can take ten seconds or more.
- **Freshness:** files created after the list was built are not found. Once the list is older than "Reuse File List" (60 minutes by default), the next search still answers from it and starts a rebuild in the background.
- **Memory:** a rebuild holds the whole list in memory for a moment while it sorts it.
- **Rebuilding by hand:** `everywhere-refresh` rebuilds the list immediately and shows the elapsed time until it is done; press Enter then to start searching.
- **Location:** `everywhere-list` reveals it. It is at `~/Library/Caches/com.runningwithcrayons.Alfred/Workflow Data/net.lostinrecursion.unindexed/everywhere-<hash>.txt`: plain text, one path per line, shortest first, folders ending in a slash. It can be several hundred megabytes, and deleting it is safe. Changing the folders or the skip list starts a new file, and the old one is deleted once the new one is built.

## Setup

### Install

Download [Unindexed.alfredworkflow](Unindexed.alfredworkflow) and double-click it.

It runs `fd`, `jq` and `ripgrep`, which you install with [Homebrew](https://brew.sh), and the `perl` that comes with macOS:

```sh
brew install fd jq ripgrep
```

### Full Disk Access

The workflow can only list what macOS lets Alfred read. Without Full Disk Access, protected folders such as `~/Library/Mail`, `~/Library/Messages` and `~/Library/Safari` are silently left out of results. To include them, turn on Alfred in System Settings → Privacy & Security → Full Disk Access.

### Configuration

In the workflow's configuration you can change the three search keywords, the folders in the saved file list, how many minutes the list is reused, and the list of names to skip (caches, `.git`, `node_modules` and similar by default). A skip entry with a slash, such as `.cargo/registry`, is skipped wherever that path appears; write entries without `~` or a leading folder.

## Planned

- A Universal Action on a folder that searches inside it, hidden files included, by walking just that folder.

## Files

- `info.plist`: the workflow definition
- `common.sh`: the skip list, query parsing, matching and Alfred output shared by the scripts
- `filelist.sh`: building, locking and searching the saved file list
- `everywhere.sh`, `library.sh`, `dotfiles.sh`: the Script Filters for `everywhere`, `lib` and `dot`
- `refresh.sh`, `reveal.sh`: the scripts behind `everywhere-refresh` and `everywhere-list`
- `icon.png`, `images/`: the icon and the screenshots shown in Alfred
- `tests/`: the test suite

## Tests

The tests run the scripts against a throwaway home folder and cache. They need [bats](https://github.com/bats-core/bats-core):

```sh
brew install bats-core
bats tests
```
