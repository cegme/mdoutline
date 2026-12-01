" outliner.vim - Outline sidebar for markdown and LaTeX files in Vim
" Maintainer: Christan Grant <https://github.com/cegme>
" Version: 1.3.0

if exists('g:loaded_outliner')
  finish
endif
if !exists('*bufwinid') || !exists('*deletebufline') || !exists('*win_gotoid')
  echohl WarningMsg | echomsg 'Outliner: requires Vim 8.1+ or Neovim' | echohl None
  finish
endif
let g:loaded_outliner = 1
let g:outliner_version = '1.3.0'

" Sidebar width in columns.
let g:outliner_width = get(g:, 'outliner_width', 20)
" Sidebar side: 'left' or 'right'.
let g:outliner_position = get(g:, 'outliner_position', 'left')
" Filetypes that get an outline. Supported: markdown, tex, plaintex.
let g:outliner_filetypes = get(g:, 'outliner_filetypes', ['markdown', 'tex', 'plaintex'])
" Open the outline when a supported buffer is entered.
let g:outliner_auto_open = get(g:, 'outliner_auto_open', 1)
" Move the cursor into the outline when it opens. 0 keeps it in the text.
let g:outliner_focus = get(g:, 'outliner_focus', 0)

command! OutlinerToggle call outliner#toggle()
command! OutlinerOpen call outliner#open()
command! OutlinerClose call outliner#close()
command! OutlinerRefresh call outliner#refresh()
command! OutlinerFocus call outliner#focus()

nnoremap <silent> <Plug>(outliner-toggle) :OutlinerToggle<CR>
nnoremap <silent> <Plug>(outliner-focus) :OutlinerFocus<CR>

" Default keys are skipped when the user already mapped the <Plug> target or
" the key. Set g:outliner_no_mappings = 1 to skip them all.
if !get(g:, 'outliner_no_mappings', 0)
  if !hasmapto('<Plug>(outliner-toggle)', 'n') && empty(maparg('<Leader>ot', 'n'))
    nmap <Leader>ot <Plug>(outliner-toggle)
  endif
  if !hasmapto('<Plug>(outliner-focus)', 'n') && empty(maparg('<Leader>of', 'n'))
    nmap <Leader>of <Plug>(outliner-focus)
  endif
endif

augroup Outliner
  autocmd!
  " Only the first hook checks the filetype. The others run when the outline
  " exists, which means the autoload file is already loaded.
  autocmd BufEnter * if index(g:outliner_filetypes, &filetype) >= 0 | call outliner#auto_open() | endif
  autocmd BufWritePost * if exists('*outliner#on_write') | call outliner#on_write() | endif
  autocmd BufDelete,BufWipeout * if exists('*outliner#on_delete') | call outliner#on_delete() | endif
  autocmd VimEnter * if exists('b:outliner_buffer') | call outliner#on_vim_enter() | endif
  " The outline must not outlive the text window.
  autocmd WinEnter * if winnr('$') == 1 && exists('b:outliner_buffer') | call outliner#last_window() | endif
  autocmd QuitPre * if exists('*outliner#on_quit_pre') | call outliner#on_quit_pre() | endif
augroup END
