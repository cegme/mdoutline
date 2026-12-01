" mdoutline.vim - Markdown outline viewer for Vim
" Maintainer: Christan Grant <https://github.com/cegme>
" Version: 1.3.0

if exists('g:loaded_mdoutline')
  finish
endif
if !exists('*bufwinid') || !exists('*deletebufline') || !exists('*win_gotoid')
  echohl WarningMsg | echomsg 'MDOutline: requires Vim 8.1+ or Neovim' | echohl None
  finish
endif
let g:loaded_mdoutline = 1
let g:mdoutline_version = '1.3.0'

" Sidebar width in columns.
let g:mdoutline_width = get(g:, 'mdoutline_width', 20)
" Sidebar side: 'left' or 'right'.
let g:mdoutline_position = get(g:, 'mdoutline_position', 'left')
" Open the outline when a markdown buffer is entered.
let g:mdoutline_auto_open = get(g:, 'mdoutline_auto_open', 1)
" Move the cursor into the outline when it opens. 0 keeps it in the text.
let g:mdoutline_focus = get(g:, 'mdoutline_focus', 0)

command! MDOutlineToggle call mdoutline#toggle()
command! MDOutlineOpen call mdoutline#open()
command! MDOutlineClose call mdoutline#close()
command! MDOutlineRefresh call mdoutline#refresh()
command! MDOutlineFocus call mdoutline#focus()

nnoremap <silent> <Plug>(mdoutline-toggle) :MDOutlineToggle<CR>
nnoremap <silent> <Plug>(mdoutline-focus) :MDOutlineFocus<CR>

" Default keys are skipped when the user already mapped the <Plug> target or
" the key. Set g:mdoutline_no_mappings = 1 to skip them all.
if !get(g:, 'mdoutline_no_mappings', 0)
  if !hasmapto('<Plug>(mdoutline-toggle)', 'n') && empty(maparg('<Leader>mo', 'n'))
    nmap <Leader>mo <Plug>(mdoutline-toggle)
  endif
  if !hasmapto('<Plug>(mdoutline-focus)', 'n') && empty(maparg('<Leader>mf', 'n'))
    nmap <Leader>mf <Plug>(mdoutline-focus)
  endif
endif

augroup MDOutline
  autocmd!
  autocmd BufEnter *.md,*.markdown call mdoutline#auto_open()
  autocmd BufWritePost *.md,*.markdown call mdoutline#on_write()
  autocmd BufDelete,BufWipeout *.md,*.markdown call mdoutline#on_delete()
  " The outline must not outlive the text window. Both hooks only call into
  " the autoload file when the outline can exist.
  autocmd WinEnter * if winnr('$') == 1 && exists('b:mdoutline_buffer') | call mdoutline#last_window() | endif
  autocmd QuitPre * if exists('*mdoutline#on_quit_pre') | call mdoutline#on_quit_pre() | endif
augroup END
