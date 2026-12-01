" mdoutline.vim - Autoload functions for markdown outline viewer
" Maintainer: Christan Grant <https://github.com/cegme>

" State. -1 means "no such buffer".
let s:outline_buffer = -1
let s:source_buffer = -1
let s:show_help = 0
" Set when the user closes the outline by hand, so auto-open stays quiet.
let s:suppressed = 0
" Set by QuitPre so a quit command can tell :q from :bdelete or :close.
let s:quitting = 0
" Parsed headers for the last buffer, keyed by changedtick.
let s:cache = {'buf': -1, 'tick': -1, 'headers': []}

" One table drives the buffer mappings, the help text and the docs.
" Users override keys with g:mdoutline_mappings = {'jump': ['<Space>']}.
let s:actions = [
  \ {'name': 'jump',    'keys': ['<CR>', '<2-LeftMouse>'], 'desc': 'jump to header',       'fn': '<SID>jump()'},
  \ {'name': 'refresh', 'keys': ['r'],                     'desc': 'refresh outline',      'fn': 'mdoutline#refresh()'},
  \ {'name': 'close',   'keys': ['q'],                     'desc': 'close outline window', 'fn': 'mdoutline#close()'},
  \ {'name': 'help',    'keys': ['?'],                     'desc': 'toggle this help',     'fn': '<SID>toggle_help()'},
\ ]

" ---------------------------------------------------------------------------
" Public API
" ---------------------------------------------------------------------------

function! mdoutline#toggle() abort
  if s:is_open()
    call mdoutline#close()
  else
    call mdoutline#open()
  endif
endfunction

" Open the outline. The optional argument overrides g:mdoutline_focus.
function! mdoutline#open(...) abort
  let s:suppressed = 0
  call s:open(a:0 ? a:1 : g:mdoutline_focus)
endfunction

" Close the outline and stop auto-open from bringing it back.
function! mdoutline#close() abort
  let s:suppressed = 1
  call s:close()
endfunction

function! mdoutline#refresh() abort
  call s:render()
endfunction

" Move the cursor between the outline and the text.
function! mdoutline#focus() abort
  if exists('b:mdoutline_buffer')
    call s:goto_text()
  elseif s:is_open()
    call win_gotoid(bufwinid(s:outline_buffer))
  else
    let s:suppressed = 0
    call s:open(1)
  endif
endfunction

" BufEnter on markdown buffers: follow the buffer, or open the outline.
function! mdoutline#auto_open() abort
  if exists('b:mdoutline_buffer') || &filetype !=# 'markdown' || &buftype !=# ''
    return
  endif
  if s:is_open()
    if bufnr('%') != s:source_buffer
      let s:source_buffer = bufnr('%')
      call s:render()
    endif
  elseif g:mdoutline_auto_open && !s:suppressed
    call s:open(g:mdoutline_focus)
  endif
endfunction

" BufWritePost on markdown buffers.
function! mdoutline#on_write() abort
  let s:quitting = 0
  if str2nr(expand('<abuf>')) == s:source_buffer
    call s:render()
  endif
endfunction

" QuitPre on any buffer.
function! mdoutline#on_quit_pre() abort
  let s:quitting = 1
endfunction

" WinEnter when the outline is the only window left. :q exits Vim. After
" :bdelete or :close, Vim stays open on another buffer and the outline closes.
function! mdoutline#last_window() abort
  let quitting = s:quitting
  let s:quitting = 0
  if quitting
    quit
    return
  endif
  let others = filter(getbufinfo({'buflisted': 1}), 'v:val.bufnr != s:source_buffer')
  call sort(others, {a, b -> get(b, 'lastused', 0) - get(a, 'lastused', 0)})
  setlocal nowinfixwidth
  if empty(others)
    enew
  else
    execute 'buffer' others[0].bufnr
  endif
endfunction

" BufDelete/BufWipeout on markdown buffers.
function! mdoutline#on_delete() abort
  if str2nr(expand('<abuf>')) == s:source_buffer
    call s:close()
  endif
endfunction

" ---------------------------------------------------------------------------
" Window and buffer handling
" ---------------------------------------------------------------------------

function! s:is_open() abort
  return s:outline_buffer != -1 && bufexists(s:outline_buffer)
endfunction

function! s:reset() abort
  let s:outline_buffer = -1
  let s:show_help = 0
endfunction

function! s:open(focus) abort
  if s:is_open()
    return
  endif
  if &filetype !=# 'markdown'
    echo 'MDOutline: Not a markdown file'
    return
  endif

  let s:source_buffer = bufnr('%')
  let text_win = win_getid()

  let side = g:mdoutline_position ==# 'right' ? 'botright' : 'topleft'
  try
    execute side g:mdoutline_width . 'vnew'
  catch /^Vim\%((\a\+)\)\=:E242/
    " Entered a buffer while Vim is closing a window. Retry when it is done.
    call timer_start(0, {-> mdoutline#auto_open()})
    return
  endtry
  let s:outline_buffer = bufnr('%')

  setlocal filetype=mdoutline buftype=nofile bufhidden=wipe noswapfile nobuflisted
  setlocal nowrap nonumber norelativenumber nocursorline nocursorcolumn nospell
  setlocal foldcolumn=0 signcolumn=no winfixwidth
  let b:mdoutline_buffer = 1
  silent! keepalt file MDOutline

  call s:map_keys()
  augroup MDOutlineBuffer
    autocmd! * <buffer>
    autocmd BufWipeout <buffer> call s:reset()
  augroup END

  call s:render()
  call cursor(b:mdoutline_first, 1)

  if !a:focus
    call win_gotoid(text_win)
  endif
endfunction

function! s:close() abort
  if !s:is_open()
    return
  endif
  let win = bufwinnr(s:outline_buffer)
  if win != -1
    silent! execute win . 'close'
  endif
  " bufhidden=wipe resets state through BufWipeout; cover a failed close.
  if s:is_open() && bufwinnr(s:outline_buffer) == -1
    execute 'silent! bwipeout' s:outline_buffer
  endif
endfunction

function! s:goto_text() abort
  if !win_gotoid(bufwinid(s:source_buffer))
    " The text buffer left its window. Reuse the previous one.
    wincmd p
    if exists('b:mdoutline_buffer')
      return
    endif
    if bufexists(s:source_buffer)
      execute 'buffer' s:source_buffer
    endif
  endif
endfunction

" ---------------------------------------------------------------------------
" Parsing and rendering
" ---------------------------------------------------------------------------

" Return [{'level', 'text', 'line_nr'}] for a buffer, cached by changedtick.
function! s:headers(bufnr) abort
  let tick = getbufvar(a:bufnr, 'changedtick')
  if s:cache.buf != a:bufnr || s:cache.tick != tick
    let s:cache = {'buf': a:bufnr, 'tick': tick, 'headers': s:parse(a:bufnr)}
  endif
  return s:cache.headers
endfunction

" Lines that can start a header or open/close a code fence. match() scans the
" whole list in C, so script code only runs on these lines.
let s:candidate = '^\%(#\{1,6}\s\| \{0,3}\%(`\{3,}\|\~\{3,}\)\)'

" ATX headers only. Lines inside fenced code blocks are skipped, so comments
" in shell snippets do not show up as headers. A header needs a space after
" the hashes and has at most 6 of them, as in CommonMark.
function! s:parse(bufnr) abort
  let headers = []
  let fence = ''
  let lines = getbufline(a:bufnr, 1, '$')
  let i = match(lines, s:candidate)
  while i != -1
    let line = lines[i]
    if line[0] ==# '#'
      if empty(fence)
        let m = matchlist(line, '^\(#\{1,6}\)\s\+\(.\{-}\)\%(\s\+#\+\)\=\s*$')
        if !empty(m) && !empty(m[2])
          call add(headers, {'level': len(m[1]), 'text': m[2], 'line_nr': i + 1})
        endif
      endif
    else
      let f = matchstr(line, '^ \{0,3}\zs\%(`\{3,}\|\~\{3,}\)')
      if empty(fence)
        let fence = f
      elseif f[0] ==# fence[0] && len(f) >= len(fence)
        let fence = ''
      endif
    endif
    let i = match(lines, s:candidate, i + 1)
  endwhile
  return headers
endfunction

function! s:help_lines() abort
  let lines = ['" ====== MDOutline Help ======']
  for action in s:actions
    call add(lines, '" ' . join(s:keys(action), ', ') . ' : ' . action.desc)
  endfor
  return lines + ['" ============================', '']
endfunction

" Draw the outline without leaving the current window.
function! s:render() abort
  if !s:is_open() || !bufexists(s:source_buffer)
    return
  endif

  let headers = s:headers(s:source_buffer)
  let lines = s:show_help ? s:help_lines() : ['Press ? for help', '']
  let first = len(lines) + 1
  if empty(headers)
    call add(lines, 'No headers found')
  else
    call extend(lines, map(copy(headers), 'repeat("  ", v:val.level - 1) . v:val.text'))
  endif

  let old_count = getbufinfo(s:outline_buffer)[0].linecount
  call setbufvar(s:outline_buffer, '&modifiable', 1)
  call setbufline(s:outline_buffer, 1, lines)
  if old_count > len(lines)
    call deletebufline(s:outline_buffer, len(lines) + 1, '$')
  endif
  call setbufvar(s:outline_buffer, '&modifiable', 0)

  call setbufvar(s:outline_buffer, 'mdoutline_headers', headers)
  call setbufvar(s:outline_buffer, 'mdoutline_first', first)
endfunction

" ---------------------------------------------------------------------------
" Mappings inside the outline buffer
" ---------------------------------------------------------------------------

function! s:keys(action) abort
  return get(get(g:, 'mdoutline_mappings', {}), a:action.name, a:action.keys)
endfunction

function! s:map_keys() abort
  for action in s:actions
    for key in s:keys(action)
      execute 'nnoremap <buffer> <silent> ' . key . ' :call ' . action.fn . '<CR>'
    endfor
  endfor
endfunction

function! s:toggle_help() abort
  let s:show_help = !s:show_help
  call s:render()
  call cursor(b:mdoutline_first, 1)
endfunction

function! s:jump() abort
  let index = line('.') - b:mdoutline_first
  if index < 0 || index >= len(b:mdoutline_headers)
    return
  endif
  let lnum = b:mdoutline_headers[index].line_nr
  call s:goto_text()
  call cursor(lnum, 1)
  normal! zvzz
endfunction
