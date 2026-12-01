# MDOutline

A NERDTree-like markdown outline viewer for Vim that displays a hierarchical table of contents in a sidebar panel.

## Features

- Outline generated from markdown headers (`#` to `######`), skipping code blocks
- Indentation matching header level
- Jump to a header with Enter or double-click
- Refresh on save
- Sidebar position, width and initial cursor placement are configurable
- Follows the markdown buffer you are editing and closes with it
- Built-in help, press `?` in the outline

## Installation

### Using vim-plug
```vim
Plug 'cegme/mdoutline'
```

### Using Vundle
```vim
Plugin 'cegme/mdoutline'
```

### Using Pathogen
```bash
cd ~/.vim/bundle && git clone https://github.com/cegme/mdoutline.git
```

## Usage

MDOutline works automatically when you open markdown files:

1. Open a markdown file (`.md` or `.markdown`).
2. The outline sidebar opens (if `g:mdoutline_auto_open` is enabled). The cursor stays in the text unless `g:mdoutline_focus` is 1.
3. Press `<Leader>mf` to move the cursor into the outline, and again to return to the text.
4. Press `<Enter>` or double-click on a header to jump to it.
5. The outline refreshes when you save the file.

Closing the outline by hand (`q` or `:MDOutlineClose`) stops auto-open for the rest of the session. `:MDOutlineToggle` brings it back.
The outline closes when its markdown buffer is deleted. `:q` in the text window exits Vim instead of leaving the outline alone.

## Commands

| Command | Description |
|---------|-------------|
| `:MDOutlineToggle` | Toggle outline sidebar |
| `:MDOutlineOpen` | Open outline sidebar |
| `:MDOutlineClose` | Close outline sidebar |
| `:MDOutlineRefresh` | Refresh outline content |
| `:MDOutlineFocus` | Move the cursor between the outline and the text |

## Mappings

| Mapping | Plug mapping | Action |
|---------|--------------|--------|
| `<Leader>mo` | `<Plug>(mdoutline-toggle)` | Toggle outline sidebar |
| `<Leader>mf` | `<Plug>(mdoutline-focus)` | Move the cursor between outline and text |

The default keys are skipped when they are already mapped or when `g:mdoutline_no_mappings` is 1.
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
let g:mdoutline_width = 40

" Sidebar position: 'left' or 'right' (default: 'left')
let g:mdoutline_position = 'right'

" Auto-open outline for markdown files (default: 1)
let g:mdoutline_auto_open = 0

" Put the cursor in the outline when it opens (default: 0, stay in the text)
let g:mdoutline_focus = 1

" Skip the default <Leader> mappings (default: 0)
let g:mdoutline_no_mappings = 1
nmap <Leader>t <Plug>(mdoutline-toggle)
nmap <Leader>T <Plug>(mdoutline-focus)

" Replace the keys for outline-window actions: jump, refresh, close, help
let g:mdoutline_mappings = {'jump': ['<CR>', 'o'], 'close': ['q', '<Esc>']}
```

The help text in the outline lists the keys currently in use.

Requires Vim 8.1 or Neovim.

## Example

When viewing a markdown file like this:
```markdown
# Introduction
Some content here...

## Getting Started
More content...

### Prerequisites
Details...

### Installation
Steps...

## Usage
How to use...

# Other stuff
Here is the other stuff.
```

The outline sidebar will show:
```
Press ? for help

Introduction
  Getting Started
    Prerequisites  
    Installation
  Usage
Other stuff
```

When you press `?` for help, the outline will display:
```
" ====== MDOutline Help ======
" ? : toggle this help
" <enter> : jump to header
" <2-click> : jump to header
" r : refresh outline
" q : close outline window
" ============================

Introduction
  Getting Started
    Prerequisites  
    Installation
  Usage
Other stuff
```

## Development

Run the tests with `test/run.sh`. They start Vim with `-u NONE` and check the outline buffer after each command.

### Automated Versioning

This plugin uses [semantic-release](https://github.com/semantic-release/semantic-release) for automated version management and releases. All version numbers across `package.json`, `package-lock.json`, and `plugin/mdoutline.vim` are automatically synchronized during releases.

### Commit Message Format

Follow [Conventional Commits](https://www.conventionalcommits.org/) for your commit messages:
- `feat:` - New features (minor version bump)
- `fix:` - Bug fixes (patch version bump)
- `docs:` - Documentation changes (patch version bump)
- `BREAKING CHANGE:` - Breaking changes (major version bump)

### Releases

Releases are automatically created when commits are pushed to the `main` branch, following semantic versioning based on commit messages.

## License

MIT License
