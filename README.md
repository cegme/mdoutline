# Outliner

[![Release](https://img.shields.io/github/v/release/cegme/outliner)](https://github.com/cegme/outliner/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/cegme/outliner/release.yml?branch=main&label=build)](https://github.com/cegme/outliner/actions/workflows/release.yml)
[![License: MIT](https://img.shields.io/github/license/cegme/outliner)](LICENSE)
![Vim 8.1+](https://img.shields.io/badge/vim-8.1%2B-019733?logo=vim&logoColor=white)

A table-of-contents sidebar for markdown and LaTeX files in Vim, in the style of NERDTree.
The outline lists every header with indentation by level, and you jump to a header with Enter.

![Outliner demo: the outline opens beside a markdown file, Enter jumps to a header, the outline refreshes on save, and a LaTeX file gets the same outline](site/demo.gif)

## Features

- Markdown outline from `#` to `######` headers, skipping fenced code blocks
- LaTeX outline from `\part` to `\subsubsection`, skipping comments and verbatim blocks
- Configurable LaTeX header commands, so `\frametitle` or a custom `\mysection` can appear
- Jump to a header with Enter or a double-click
- Refresh on save
- Follows the buffer you are editing and closes when that buffer is deleted
- The cursor stays in the text when the outline opens, or goes to the outline with `g:outliner_focus`
- Configurable side, width and keys
- Pure Vimscript with no dependencies, loaded on demand through `autoload`
- Press `?` in the outline to list its keys

## Comparison with other plugins

Two common ways to get an outline in Vim are `:Toc` from [vim-markdown](https://github.com/preservim/vim-markdown) and [Tagbar](https://github.com/preservim/tagbar).

`:Toc` opens a quickfix window of the headers in a markdown file, and `:Toch` and `:Toct` open it in a horizontal window or a new tab.
It is one command in a larger markdown package that also provides folding, header motions and syntax highlighting.
It lists markdown only. Outliner adds LaTeX and a sidebar that follows the buffer you are editing.

Tagbar shows the tags that a ctags program generates for the current file in a sidebar.
It covers many languages, and it needs a ctags executable such as Universal Ctags.
Headers appear only when the installed ctags can parse the filetype.
Outliner reads headers with Vimscript, so it needs no external program, and `g:outliner_tex_headers` sets which LaTeX commands count as headers.

Outliner lists headers and nothing else.
Choose vim-markdown if you want folding and editing helpers for markdown, and Tagbar if you want one sidebar for code in many languages.

## Installation

Requires Vim 8.1 or newer. Tested on Vim 9.2. Neovim has not been tested.

Outliner is also listed on [vim.org](https://www.vim.org/scripts/script.php?script_id=6232) with a zip download.

### vim-plug

```vim
Plug 'cegme/outliner'
```

### Vim 8 native packages

```bash
git clone https://github.com/cegme/outliner.git ~/.vim/pack/plugins/start/outliner
```

### Vundle

```vim
Plugin 'cegme/outliner'
```

### Pathogen

```bash
cd ~/.vim/bundle && git clone https://github.com/cegme/outliner.git
```

## Quick start

Open a `.md` or `.tex` file. The outline appears on the left.
Press `<Leader>of` to move into it, `j` and `k` to pick a header, and `<Enter>` to jump.
Press `<Leader>ot` to hide or show it.

## Usage

Outliner works automatically when you open a supported file:

1. Open a markdown or LaTeX file. Vim must detect the filetype as `markdown`, `tex` or `plaintex`.
2. The outline sidebar opens if `g:outliner_auto_open` is enabled. The cursor stays in the text unless `g:outliner_focus` is 1.
3. Press `<Leader>of` to move the cursor into the outline, and again to return to the text.
4. Press `<Enter>` or double-click on a header to jump to it.
5. The outline refreshes when you save the file.

The outline follows the file you are editing. Switching from a markdown buffer to a LaTeX buffer rebuilds it with the LaTeX rules.
Closing the outline by hand (`q` or `:OutlinerClose`) stops auto-open for the rest of the session. `:OutlinerToggle` brings it back.
The outline closes when its buffer is deleted. `:q` in the text window exits Vim instead of leaving the outline alone.

## Commands

| Command | Description |
|---------|-------------|
| `:OutlinerToggle` | Toggle outline sidebar |
| `:OutlinerOpen` | Open outline sidebar |
| `:OutlinerClose` | Close outline sidebar |
| `:OutlinerRefresh` | Refresh outline content |
| `:OutlinerFocus` | Move the cursor between the outline and the text |

## Mappings

| Mapping | Plug mapping | Action |
|---------|--------------|--------|
| `<Leader>ot` | `<Plug>(outliner-toggle)` | Toggle outline sidebar |
| `<Leader>of` | `<Plug>(outliner-focus)` | Move the cursor between outline and text |

The default keys are skipped when they are already mapped or when `g:outliner_no_mappings` is 1.
Mapping the `<Plug>` names yourself also skips the default key.

Within the outline window:

| Key | Action |
|-----|--------|
| `<Enter>`, `<2-LeftMouse>` | Jump to header |
| `r` | Refresh outline |
| `q` | Close outline window |
| `?` | Toggle help text |

## Configuration

Add these to your `.vimrc`:

```vim
" Sidebar width (default: 20)
let g:outliner_width = 40

" Sidebar position: 'left' or 'right' (default: 'left')
let g:outliner_position = 'right'

" Open the outline when a supported file is entered (default: 1)
let g:outliner_auto_open = 0

" Filetypes that get an outline (default: markdown, tex and plaintex)
let g:outliner_filetypes = ['markdown']

" Put the cursor in the outline when it opens (default: 0, stay in the text)
let g:outliner_focus = 1

" Skip the default <Leader> mappings (default: 0)
let g:outliner_no_mappings = 1
nmap <Leader>t <Plug>(outliner-toggle)
nmap <Leader>T <Plug>(outliner-focus)

" Replace the keys for outline-window actions: jump, refresh, close, help
let g:outliner_mappings = {'jump': ['<CR>', 'o'], 'close': ['q', '<Esc>']}
```

The help text in the outline lists the keys currently in use.

## LaTeX

The outline lists these commands by default, from shallowest to deepest.

| Command | Level |
|---------|-------|
| `\part` | 1 |
| `\chapter` | 2 |
| `\section` | 3 |
| `\subsection` | 4 |
| `\subsubsection` | 5 |

`\paragraph` (level 6) and `\subparagraph` (level 7) are not listed by default, because many papers use them for run-in labels such as "Goal." and "Procedure.".
Add them with `let g:outliner_tex_headers = {'paragraph': 6, 'subparagraph': 7}`.

The starred form (`\section*{Title}`) and the short-title form (`\section[Short]{Long}`) are both read.
The command must start the line. Commented lines and the `verbatim`, `Verbatim`, `lstlisting`, `minted` and `comment` environments are skipped.
Common markup in a title is cleaned for display, so `\emph{and}` becomes `and` and `\&` becomes `&`.

Documents use different sets of commands, so `g:outliner_tex_headers` maps a command name to a level.
Entries are merged over the defaults. Only the order of the levels matters, and a level of 0 hides a command.

```vim
" Beamer slides: show frame titles one level below sections
let g:outliner_tex_headers = {'frametitle': 4}

" A class with its own sectioning command, and paragraph headings listed too
let g:outliner_tex_headers = {'mysection': 3, 'paragraph': 6}

" Hide \part in a book
let g:outliner_tex_headers = {'part': 0}
```

A header is indented one step under the closest earlier header with a smaller level.
A paper that uses `\section` and `\subsection` starts at the left edge, and a level that the file skips leaves no gap.
Changing `g:outliner_tex_headers` takes effect at the next `:OutlinerRefresh` or save.

## Example

A markdown file like this:

```markdown
# Introduction
Some content here...

## Getting Started

### Prerequisites

### Installation

## Usage

# Other stuff
```

and a LaTeX file like this:

```latex
\section{Introduction}
\subsection{Getting Started}
\subsubsection{Prerequisites}
\subsection{Usage}
\section{Other stuff}
```

both give this outline:

```
Press ? for help

Introduction
  Getting Started
    Prerequisites
  Usage
Other stuff
```

## Development

Run the tests with `test/run.sh`. They start Vim with `-u NONE` and check the outline buffer after each command.

The landing page is `site/index.html`. `scripts/publish_site.sh --push` copies `site/` to the root of the `gh-pages` branch, which GitHub Pages serves.

The plugin itself is Vimscript only. The demo GIF is recorded from the real plugin by a developer script, `uv run scripts/make_demo.py`, which is not loaded by the plugin. Run it again after changing the interface.

### Automated Versioning

This plugin uses [semantic-release](https://github.com/semantic-release/semantic-release) for automated version management and releases. All version numbers across `package.json`, `package-lock.json`, and `plugin/outliner.vim` are automatically synchronized during releases.

### Commit Message Format

Follow [Conventional Commits](https://www.conventionalcommits.org/) for your commit messages:
- `feat:` - New features (minor version bump)
- `fix:` - Bug fixes (patch version bump)
- `docs:` - Documentation changes (patch version bump)
- `BREAKING CHANGE:` - Breaking changes (major version bump)

### Releases

Releases are automatically created when commits are pushed to the `main` branch, following semantic versioning based on commit messages.

## License

MIT. See [LICENSE](LICENSE).
