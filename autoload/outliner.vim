" outliner.vim - Autoload functions for the outline viewer (markdown and LaTeX)
" Maintainer: Christan Grant <https://github.com/cegme>

" State. -1 means "no such buffer".
let s:outline_buffer = -1
let s:source_buffer = -1
let s:show_help = 0
" Set when the user closes the outline by hand, so auto-open stays quiet.
let s:suppressed = 0
" Set by QuitPre so a quit command can tell :q from :bdelete or :close.
let s:quitting = 0
" Parsed headers for the last buffer, keyed by changedtick, filetype and config.
let s:cache = {'buf': -1, 'tick': -1, 'ft': '', 'cfg': {}, 'headers': []}

" Filetype -> parser. g:outliner_filetypes picks which of these are used.
let s:parsers = {
  \ 'markdown': 's:parse_markdown',
  \ 'tex':      's:parse_tex',
  \ 'plaintex': 's:parse_tex',
\ }

" LaTeX sectioning commands and their level. Only the order matters. Users
" add or change entries with g:outliner_tex_headers, and a level of 0 hides one.
" \paragraph and \subparagraph are left out because they are mostly run-in
" labels. They can be added with {'paragraph': 6, 'subparagraph': 7}.
let s:tex_defaults = {
  \ 'part': 1, 'chapter': 2, 'section': 3, 'subsection': 4, 'subsubsection': 5,
\ }
" Environments whose content is not parsed.
let s:tex_skip = ['verbatim', 'Verbatim', 'lstlisting', 'minted', 'comment']

" One table drives the buffer mappings, the help text and the docs.
" Users override keys with g:outliner_mappings = {'jump': ['<Space>']}.
let s:actions = [
  \ {'name': 'jump',    'keys': ['<CR>', '<2-LeftMouse>'], 'desc': 'jump',                'fn': '<SID>jump()'},
  \ {'name': 'refresh', 'keys': ['r'],                     'desc': 'refresh',             'fn': 'outliner#refresh()'},
  \ {'name': 'close',   'keys': ['q'],                     'desc': 'close',               'fn': 'outliner#close()'},
  \ {'name': 'help',    'keys': ['?'],                     'desc': 'toggle help',         'fn': '<SID>toggle_help()'},
\ ]

" ---------------------------------------------------------------------------
" Public API
" ---------------------------------------------------------------------------

function! outliner#toggle() abort
  if s:is_open()
    call outliner#close()
  else
    call outliner#open()
  endif
endfunction

" Open the outline. The optional argument overrides g:outliner_focus.
function! outliner#open(...) abort
  let s:suppressed = 0
  call s:open(a:0 ? a:1 : g:outliner_focus)
endfunction

" Close the outline and stop auto-open from bringing it back.
function! outliner#close() abort
  let s:suppressed = 1
  call s:close()
endfunction

function! outliner#refresh() abort
  call s:render()
endfunction

" Move the cursor between the outline and the text.
function! outliner#focus() abort
  if exists('b:outliner_buffer')
    call s:goto_text()
  elseif s:is_open()
    call win_gotoid(bufwinid(s:outline_buffer))
  else
    let s:suppressed = 0
    call s:open(1)
  endif
endfunction

" BufEnter on supported buffers: follow the buffer, or open the outline.
function! outliner#auto_open() abort
  if exists('b:outliner_buffer') || !s:supported(&filetype) || &buftype !=# ''
    return
  endif
  if s:is_open()
    if bufnr('%') != s:source_buffer
      let s:source_buffer = bufnr('%')
      call s:render()
    endif
  elseif g:outliner_auto_open && !s:suppressed
    call s:open(g:outliner_focus)
  endif
endfunction

" BufWritePost on any buffer.
function! outliner#on_write() abort
  let s:quitting = 0
  if str2nr(expand('<abuf>')) == s:source_buffer
    call s:render()
  endif
endfunction

" VimEnter. After startup Vim moves the cursor to the first window, which is
" the outline when it opened for the file given on the command line.
function! outliner#on_vim_enter() abort
  if exists('b:outliner_buffer') && !g:outliner_focus
    call s:goto_text()
  endif
endfunction

" QuitPre on any buffer.
function! outliner#on_quit_pre() abort
  let s:quitting = 1
endfunction

" WinEnter when the outline is the only window left. :q exits Vim. After
" :bdelete or :close, Vim stays open on another buffer and the outline closes.
function! outliner#last_window() abort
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

" BufDelete/BufWipeout on any buffer.
function! outliner#on_delete() abort
  if str2nr(expand('<abuf>')) == s:source_buffer
    call s:close()
  endif
endfunction

" ---------------------------------------------------------------------------
" Window and buffer handling
" ---------------------------------------------------------------------------

function! s:supported(ft) abort
  return has_key(s:parsers, a:ft) && index(g:outliner_filetypes, a:ft) >= 0
endfunction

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
  if !s:supported(&filetype)
    echo 'Outliner: No outline for filetype "' . &filetype . '"'
    return
  endif

  let s:source_buffer = bufnr('%')
  let text_win = win_getid()

  let side = g:outliner_position ==# 'right' ? 'botright' : 'topleft'
  try
    execute side g:outliner_width . 'vnew'
  catch /^Vim\%((\a\+)\)\=:E242/
    " Entered a buffer while Vim is closing a window. Retry when it is done.
    call timer_start(0, {-> outliner#auto_open()})
    return
  endtry
  let s:outline_buffer = bufnr('%')

  setlocal filetype=outliner buftype=nofile bufhidden=wipe noswapfile nobuflisted
  setlocal nowrap nonumber norelativenumber nocursorline nocursorcolumn nospell
  setlocal foldcolumn=0 signcolumn=no winfixwidth
  let b:outliner_buffer = 1
  silent! keepalt file Outliner

  call s:map_keys()
  augroup OutlinerBuffer
    autocmd! * <buffer>
    autocmd BufWipeout <buffer> call s:reset()
  augroup END

  call s:render()
  call cursor(b:outliner_first, 1)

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
    if exists('b:outliner_buffer')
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

" Return [{'level', 'text', 'line_nr'}] for a buffer. The result is cached until
" the text, the filetype or the header config changes.
function! s:headers(bufnr) abort
  let tick = getbufvar(a:bufnr, 'changedtick')
  let ft = getbufvar(a:bufnr, '&filetype')
  let cfg = s:config(ft)
  let c = s:cache
  if c.buf != a:bufnr || c.tick != tick || c.ft !=# ft || c.cfg != cfg
    let lines = getbufline(a:bufnr, 1, '$')
    let headers = has_key(s:parsers, ft) ? call(function(s:parsers[ft]), [lines, cfg]) : []
    let s:cache = {'buf': a:bufnr, 'tick': tick, 'ft': ft, 'cfg': cfg, 'headers': headers}
  endif
  return s:cache.headers
endfunction

" Parser settings that can change while Vim runs. Always a Dictionary.
function! s:config(ft) abort
  if a:ft ==# 'tex' || a:ft ==# 'plaintex'
    let cfg = {}
    for [name, level] in items(extend(copy(s:tex_defaults), get(g:, 'outliner_tex_headers', {})))
      if level > 0
        let cfg[substitute(name, '^\\', '', '')] = level
      endif
    endfor
    return cfg
  endif
  return {}
endfunction

" ---- Markdown -------------------------------------------------------------

" Lines that can start a header or open/close a code fence. match() scans the
" whole list in C, so script code only runs on these lines.
let s:candidate = '^\%(#\{1,6}\s\| \{0,3}\%(`\{3,}\|\~\{3,}\)\)'

" ATX headers only. Lines inside fenced code blocks are skipped, so comments
" in shell snippets do not show up as headers. A header needs a space after
" the hashes and has at most 6 of them, as in CommonMark.
function! s:parse_markdown(lines, cfg) abort
  let headers = []
  let fence = ''
  let lines = a:lines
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

" ---- LaTeX ----------------------------------------------------------------

" \section{Title}, \section*{Title} and \section[Short]{Title}, with the command
" at the start of a line. Lines in comments and in verbatim-like environments
" are skipped. A header is indented one step under the closest earlier header
" with a smaller level, so a paper without chapters starts at the left edge and
" a skipped level leaves no gap.
function! s:parse_tex(lines, cfg) abort
  if empty(a:cfg)
    return []
  endif
  let names = join(map(keys(a:cfg), 'escape(v:val, "\\.*$^~[]")'), '\|')
  let envs = join(s:tex_skip, '\|')
  let candidate = '^\s*\%(\\\%(' . names . '\)\*\=\s*[[{]\|\\\%(begin\|end\){\%(' . envs . '\)\*\=}\)'
  let command = '^\s*\\\(' . names . '\)\*\=\s*'
  let headers = []
  let skipping = ''
  let lines = a:lines
  let i = match(lines, candidate)
  while i != -1
    let line = lines[i]
    let env = matchlist(line, '^\s*\\\(begin\|end\){\(\w\+\)')
    if !empty(env)
      if empty(skipping) && env[1] ==# 'begin'
        let skipping = env[2]
      elseif env[1] ==# 'end' && env[2] ==# skipping
        let skipping = ''
      endif
    elseif empty(skipping)
      let text = s:tex_title(line, command)
      if !empty(text)
        let name = matchlist(line, command)[1]
        call add(headers, {'level': a:cfg[name], 'text': text, 'line_nr': i + 1})
      endif
    endif
    let i = match(lines, candidate, i + 1)
  endwhile

  let stack = []
  for header in headers
    let level = header.level
    while !empty(stack) && stack[-1] >= level
      call remove(stack, -1)
    endwhile
    let header.level = len(stack) + 1
    call add(stack, level)
  endfor
  return headers
endfunction

" The mandatory argument of a sectioning command, cleaned for display.
function! s:tex_title(line, command) abort
  let line = substitute(a:line, '\\\@<!%.*$', '', '')
  let pos = matchend(line, a:command)
  if pos == -1
    return ''
  endif
  if line[pos] ==# '['
    let close = stridx(line, ']', pos)
    let pos = close == -1 ? len(line) : matchend(line, '^\s*', close + 1)
  endif
  if line[pos] !=# '{'
    return ''
  endif
  " Take the balanced {...}. A title that continues on the next line keeps
  " the rest of this one.
  let depth = 0
  let text = ''
  for ch in split(strpart(line, pos), '\zs')
    if ch ==# '{'
      let depth += 1
      if depth == 1
        continue
      endif
    elseif ch ==# '}'
      let depth -= 1
      if depth == 0
        break
      endif
    endif
    let text .= ch
  endfor

  let text = substitute(text, '\\label\s*{[^}]*}', '', 'g')
  for i in range(3)
    let text = substitute(text, '\\\%(emph\|textbf\|textit\|texttt\|textsc\|underline\)\s*{\([^{}]*\)}', '\1', 'g')
  endfor
  let text = substitute(text, '\\\([&%$#_{}]\)', '\1', 'g')
  let text = substitute(text, '\\\\\|\~', ' ', 'g')
  return substitute(substitute(text, '\s\+', ' ', 'g'), '^ \| $', '', 'g')
endfunction

" ---- Shared ---------------------------------------------------------------

" Short lines, since the default sidebar is only 20 columns wide.
function! s:help_lines() abort
  let lines = ['" Outliner keys']
  for action in s:actions
    let keys = filter(copy(s:keys(action)), 'v:val !~# "Mouse"')
    call add(lines, '" ' . join(keys, ',') . ' ' . action.desc)
  endfor
  return lines + ['', '']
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

  call setbufvar(s:outline_buffer, 'outliner_headers', headers)
  call setbufvar(s:outline_buffer, 'outliner_first', first)
endfunction

" ---------------------------------------------------------------------------
" Mappings inside the outline buffer
" ---------------------------------------------------------------------------

function! s:keys(action) abort
  return get(get(g:, 'outliner_mappings', {}), a:action.name, a:action.keys)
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
  call cursor(b:outliner_first, 1)
endfunction

function! s:jump() abort
  let index = line('.') - b:outliner_first
  if index < 0 || index >= len(b:outliner_headers)
    return
  endif
  let lnum = b:outliner_headers[index].line_nr
  call s:goto_text()
  call cursor(lnum, 1)
  normal! zvzz
endfunction
