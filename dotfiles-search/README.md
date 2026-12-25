# Dotfiles Search

Spotlight does not index dot-prefixed folders, and leaves most of `~/Library` out of file search, so Alfred cannot find anything in `~/.config`, `~/.ssh`, `~/Library/Application Support` and the like. This workflow searches them directly with `fd`.

![Searching dotfiles](images/about/keyword.png)

## Install

Download [Dotfiles Search.alfredworkflow](Dotfiles%20Search.alfredworkflow) and double-click it.

Requires `fd` and `jq`:

```sh
brew install fd jq
```

## Usage

| Keyword | Searches | Speed |
|---|---|---|
| `dot` | Dot-prefixed files and folders at the top of your home folder, and everything inside them | Under a second |
| `lib` | The top five levels of `~/Library` | Under a second |
| `liball` | Every file in `~/Library` | Several seconds |

Type a keyword followed by one or more words. Every word must appear somewhere in the path (case-insensitive). The shortest paths come first, up to 40 results.

- Enter opens the file or folder.
- Alfred's file actions work on the results.

`dot` does not find hidden files inside visible folders such as `~/Documents`.

## Configuration

In the workflow's configuration you can change the three keywords, the depth of the `lib` search, and the list of names to skip (caches, `.git`, `node_modules` and similar by default).

## Files

- `info.plist`: the workflow definition
- `common.sh`: matching, ranking and Alfred output shared by the Script Filters
- `search.sh`, `library.sh`, `library-all.sh`: the Script Filters for `dot`, `lib` and `liball`
- `icon.png`, `images/`: the icon and the screenshot shown in Alfred
