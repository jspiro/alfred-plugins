# Dotfiles Search

Spotlight does not index dot-prefixed folders, so Alfred's file search cannot find anything in `~/.config`, `~/.ssh` and the like. This workflow searches them directly with `fd`.

## Install

Download [Dotfiles Search.alfredworkflow](Dotfiles%20Search.alfredworkflow) and double-click it.

Requires `fd` and `jq`:

```sh
brew install fd jq
```

## Usage

Type `dot` followed by one or more words. Every word must appear somewhere in the path (case-insensitive). The shortest paths come first, up to 40 results.

- Enter opens the file or folder.
- Alfred's file actions work on the results.

It covers the dot-prefixed entries at the top of your home folder and everything inside them. It does not find hidden files inside visible folders such as `~/Documents`.

## Configuration

In the workflow's configuration you can change the keyword and the list of names to skip (caches, `.git`, `node_modules` and similar by default).

## Files

- `info.plist`: the workflow definition
- `search.sh`: the Script Filter that lists and ranks matches
- `icon.png`: the workflow icon
