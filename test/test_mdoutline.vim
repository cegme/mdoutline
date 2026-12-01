" Run with test/run.sh. Uses only the plugin's commands and the outline buffer.
set nocompatible
filetype on
let s:root = fnamemodify(expand('<sfile>'), ':p:h:h')
execute 'set runtimepath^=' . fnameescape(s:root)
runtime plugin/mdoutline.vim

let s:tmp = tempname()
call mkdir(s:tmp, 'p')

function! s:md(name, lines) abort
  let path = s:tmp . '/' . a:name
  call writefile(a:lines, path)
  return path
endfunction

function! s:outline_win() abort
  return bufwinnr('^MDOutline$')
endfunction

function! s:outline_lines() abort
  return getbufline(bufnr('^MDOutline$'), 1, '$')
endfunction

" Fresh editor state before each test.
function! s:setup() abort
  let g:mdoutline_focus = 0
  let g:mdoutline_auto_open = 0
  unlet! g:mdoutline_mappings
  " Opening clears the "user closed it" flag left by earlier tests.
  enew
  setfiletype markdown
  MDOutlineOpen
  silent! %bwipeout!
  only
endfunction

function! Test_renders_headers() abort
  execute 'edit' s:md('a.md', [
    \ '# Title', 'text', '## Sub ##', '#tag', '### C# notes', '####### seven',
    \ '```bash', '# not a header', '```', '~~~~', '# also not', '~~~~', '# Last'])
  MDOutlineOpen
  call assert_equal(['Press ? for help', '', 'Title', '  Sub', '    C# notes', 'Last'], s:outline_lines())
endfunction

function! Test_no_headers() abort
  execute 'edit' s:md('b.md', ['just text'])
  MDOutlineOpen
  call assert_equal(['Press ? for help', '', 'No headers found'], s:outline_lines())
endfunction

function! Test_focus_default_stays_in_text() abort
  execute 'edit' s:md('c.md', ['# One'])
  MDOutlineOpen
  call assert_false(exists('b:mdoutline_buffer'))
  call assert_equal('c.md', expand('%:t'))
endfunction

function! Test_focus_option_enters_outline() abort
  let g:mdoutline_focus = 1
  execute 'edit' s:md('d.md', ['# One'])
  MDOutlineOpen
  call assert_true(exists('b:mdoutline_buffer'))
  call assert_equal(3, line('.'))
endfunction

function! Test_focus_command_toggles_window() abort
  execute 'edit' s:md('e.md', ['# One'])
  MDOutlineOpen
  MDOutlineFocus
  call assert_true(exists('b:mdoutline_buffer'))
  MDOutlineFocus
  call assert_equal('e.md', expand('%:t'))
endfunction

function! Test_focus_command_opens_closed_outline() abort
  execute 'edit' s:md('f.md', ['# One'])
  MDOutlineFocus
  call assert_true(exists('b:mdoutline_buffer'))
endfunction

function! Test_jump_to_header() abort
  execute 'edit' s:md('g.md', ['# One', 'x', 'x', '## Two', 'x', '# Three'])
  MDOutlineOpen
  MDOutlineFocus
  call cursor(4, 1)
  execute "normal \<CR>"
  call assert_equal('g.md', expand('%:t'))
  call assert_equal(4, line('.'))
endfunction

function! Test_jump_on_hint_line_does_nothing() abort
  execute 'edit' s:md('h.md', ['x', '# One'])
  MDOutlineOpen
  MDOutlineFocus
  call cursor(1, 1)
  execute "normal \<CR>"
  call assert_true(exists('b:mdoutline_buffer'))
endfunction

function! Test_refresh_after_write_keeps_cursor_in_text() abort
  let path = s:md('i.md', ['# One'])
  execute 'edit' path
  MDOutlineOpen
  call append(1, '## Two')
  write
  call assert_equal(['Press ? for help', '', 'One', '  Two'], s:outline_lines())
  call assert_equal('i.md', expand('%:t'))
endfunction

function! Test_help_comes_from_mapping_table() abort
  let g:mdoutline_mappings = {'close': ['Q']}
  execute 'edit' s:md('j.md', ['# One'])
  MDOutlineOpen
  MDOutlineFocus
  execute 'normal ?'
  let lines = s:outline_lines()
  call assert_true(index(lines, '" Q : close outline window') >= 0, string(lines))
  call assert_equal('One', lines[-1])
  call assert_equal('One', getline('.'))
  execute 'normal Q'
  call assert_equal(-1, s:outline_win())
endfunction

function! Test_custom_key_replaces_default() abort
  let g:mdoutline_mappings = {'refresh': ['R']}
  execute 'edit' s:md('k.md', ['# One'])
  MDOutlineOpen
  MDOutlineFocus
  call assert_equal('', maparg('r', 'n'))
  call assert_match('refresh', maparg('R', 'n'))
endfunction

function! Test_outline_follows_markdown_buffer() abort
  let g:mdoutline_auto_open = 1
  execute 'edit' s:md('l1.md', ['# First'])
  call assert_equal(['Press ? for help', '', 'First'], s:outline_lines())
  execute 'edit' s:md('l2.md', ['# Second', '## Child'])
  call assert_equal(['Press ? for help', '', 'Second', '  Child'], s:outline_lines())
  call assert_equal(2, winnr('$'))
endfunction

function! Test_manual_close_suppresses_auto_open() abort
  let g:mdoutline_auto_open = 1
  execute 'edit' s:md('m1.md', ['# One'])
  call assert_notequal(-1, s:outline_win())
  MDOutlineClose
  execute 'edit' s:md('m2.md', ['# Two'])
  call assert_equal(-1, s:outline_win())
  MDOutlineToggle
  call assert_notequal(-1, s:outline_win())
endfunction

function! Test_outline_is_not_listed() abort
  execute 'edit' s:md('n.md', ['# One'])
  MDOutlineOpen
  call assert_equal(0, getbufinfo(bufnr('^MDOutline$'))[0].listed)
endfunction

function! Test_closes_when_source_buffer_is_deleted() abort
  let g:mdoutline_auto_open = 0
  execute 'edit' s:md('o.md', ['# One'])
  MDOutlineOpen
  bwipeout! o.md
  call assert_equal(-1, s:outline_win())
  call assert_equal(1, winnr('$'))
endfunction

function! Test_closes_when_source_buffer_is_bdeleted() abort
  execute 'edit' s:md('o2.md', ['# One'])
  MDOutlineOpen
  call assert_notequal(-1, s:outline_win())
  bdelete
  call assert_equal(-1, s:outline_win())
  call assert_equal(1, winnr('$'))
endfunction

function! Test_closes_when_source_buffer_is_bdeleted_with_auto_open() abort
  let g:mdoutline_auto_open = 1
  execute 'edit' s:md('o3.md', ['# One'])
  call assert_notequal(-1, s:outline_win())
  " The replacement buffer is not markdown, so the outline must not linger.
  enew
  bdelete o3.md
  call assert_equal(-1, s:outline_win())
endfunction

function! Test_outline_follows_to_next_markdown_after_bdelete() abort
  let g:mdoutline_auto_open = 1
  execute 'edit' s:md('o4a.md', ['# Alpha'])
  execute 'edit' s:md('o4b.md', ['# Beta'])
  call assert_equal(['Press ? for help', '', 'Beta'], s:outline_lines())
  bdelete
  " Auto-open retries on a timer while Vim finishes closing the window.
  sleep 50m
  call assert_equal('o4a.md', expand('%:t'))
  call assert_equal(['Press ? for help', '', 'Alpha'], s:outline_lines())
  call assert_equal(2, winnr('$'))
endfunction

function! Test_outline_stays_when_other_buffer_is_deleted() abort
  execute 'edit' s:md('o5a.md', ['# Alpha'])
  execute 'edit' s:md('o5b.md', ['# Beta'])
  MDOutlineOpen
  bdelete o5a.md
  call assert_notequal(-1, s:outline_win())
endfunction

function! Test_close_of_text_window_keeps_vim_open() abort
  execute 'edit' s:md('q1.md', ['# One'])
  MDOutlineOpen
  close
  call assert_equal(-1, s:outline_win())
  call assert_equal(1, winnr('$'))
endfunction

function! Test_non_markdown_buffer_is_ignored() abort
  execute 'edit' s:md('p.txt', ['# One'])
  MDOutlineOpen
  call assert_equal(-1, s:outline_win())
endfunction

" Runner
let s:failed = 0
for s:name in sort(map(split(execute('function /^Test_'), "\n"), 'matchstr(v:val, "Test_\\w\\+")'))
  call s:setup()
  let v:errors = []
  try
    execute 'call ' . s:name . '()'
  catch
    call add(v:errors, 'exception: ' . v:exception . ' @ ' . v:throwpoint)
  endtry
  if empty(v:errors)
    call writefile(['ok    ' . s:name], '/dev/stdout')
  else
    let s:failed += 1
    call writefile(['FAIL  ' . s:name] + map(copy(v:errors), '"        " . v:val'), '/dev/stdout')
  endif
endfor
call delete(s:tmp, 'rf')
execute s:failed ? 'cquit' : 'qall!'
