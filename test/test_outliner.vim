" Run with test/run.sh. Uses only the plugin's commands and the outline buffer.
set nocompatible
filetype on
let s:root = fnamemodify(expand('<sfile>'), ':p:h:h')
execute 'set runtimepath^=' . fnameescape(s:root)
runtime plugin/outliner.vim

let s:tmp = tempname()
call mkdir(s:tmp, 'p')

function! s:md(name, lines) abort
  let path = s:tmp . '/' . a:name
  call writefile(a:lines, path)
  return path
endfunction

function! s:outline_win() abort
  return bufwinnr('^Outliner$')
endfunction

function! s:outline_lines() abort
  return getbufline(bufnr('^Outliner$'), 1, '$')
endfunction

" Fresh editor state before each test.
function! s:setup() abort
  let g:outliner_focus = 0
  let g:outliner_auto_open = 0
  let g:outliner_filetypes = ['markdown', 'tex', 'plaintex']
  unlet! g:outliner_mappings g:outliner_tex_headers
  " Opening clears the "user closed it" flag left by earlier tests.
  enew
  setfiletype markdown
  OutlinerOpen
  silent! %bwipeout!
  only
endfunction

function! Test_renders_headers() abort
  execute 'edit' s:md('a.md', [
    \ '# Title', 'text', '## Sub ##', '#tag', '### C# notes', '####### seven',
    \ '```bash', '# not a header', '```', '~~~~', '# also not', '~~~~', '# Last'])
  OutlinerOpen
  call assert_equal(['Press ? for help', '', 'Title', '  Sub', '    C# notes', 'Last'], s:outline_lines())
endfunction

function! Test_no_headers() abort
  execute 'edit' s:md('b.md', ['just text'])
  OutlinerOpen
  call assert_equal(['Press ? for help', '', 'No headers found'], s:outline_lines())
endfunction

function! Test_focus_default_stays_in_text() abort
  execute 'edit' s:md('c.md', ['# One'])
  OutlinerOpen
  call assert_false(exists('b:outliner_buffer'))
  call assert_equal('c.md', expand('%:t'))
endfunction

function! Test_focus_option_enters_outline() abort
  let g:outliner_focus = 1
  execute 'edit' s:md('d.md', ['# One'])
  OutlinerOpen
  call assert_true(exists('b:outliner_buffer'))
  call assert_equal(3, line('.'))
endfunction

function! Test_focus_command_toggles_window() abort
  execute 'edit' s:md('e.md', ['# One'])
  OutlinerOpen
  OutlinerFocus
  call assert_true(exists('b:outliner_buffer'))
  OutlinerFocus
  call assert_equal('e.md', expand('%:t'))
endfunction

function! Test_focus_command_opens_closed_outline() abort
  execute 'edit' s:md('f.md', ['# One'])
  OutlinerFocus
  call assert_true(exists('b:outliner_buffer'))
endfunction

function! Test_jump_to_header() abort
  execute 'edit' s:md('g.md', ['# One', 'x', 'x', '## Two', 'x', '# Three'])
  OutlinerOpen
  OutlinerFocus
  call cursor(4, 1)
  execute "normal \<CR>"
  call assert_equal('g.md', expand('%:t'))
  call assert_equal(4, line('.'))
endfunction

function! Test_jump_on_hint_line_does_nothing() abort
  execute 'edit' s:md('h.md', ['x', '# One'])
  OutlinerOpen
  OutlinerFocus
  call cursor(1, 1)
  execute "normal \<CR>"
  call assert_true(exists('b:outliner_buffer'))
endfunction

function! Test_refresh_after_write_keeps_cursor_in_text() abort
  let path = s:md('i.md', ['# One'])
  execute 'edit' path
  OutlinerOpen
  call append(1, '## Two')
  write
  call assert_equal(['Press ? for help', '', 'One', '  Two'], s:outline_lines())
  call assert_equal('i.md', expand('%:t'))
endfunction

function! Test_help_comes_from_mapping_table() abort
  let g:outliner_mappings = {'close': ['Q']}
  execute 'edit' s:md('j.md', ['# One'])
  OutlinerOpen
  OutlinerFocus
  execute 'normal ?'
  let lines = s:outline_lines()
  call assert_true(index(lines, '" Q close') >= 0, string(lines))
  call assert_equal('One', lines[-1])
  call assert_true(max(map(copy(lines), 'strlen(v:val)')) <= g:outliner_width, 'help fits the sidebar')
  call assert_equal('One', getline('.'))
  execute 'normal Q'
  call assert_equal(-1, s:outline_win())
endfunction

function! Test_custom_key_replaces_default() abort
  let g:outliner_mappings = {'refresh': ['R']}
  execute 'edit' s:md('k.md', ['# One'])
  OutlinerOpen
  OutlinerFocus
  call assert_equal('', maparg('r', 'n'))
  call assert_match('refresh', maparg('R', 'n'))
endfunction

function! Test_outline_follows_markdown_buffer() abort
  let g:outliner_auto_open = 1
  execute 'edit' s:md('l1.md', ['# First'])
  call assert_equal(['Press ? for help', '', 'First'], s:outline_lines())
  execute 'edit' s:md('l2.md', ['# Second', '## Child'])
  call assert_equal(['Press ? for help', '', 'Second', '  Child'], s:outline_lines())
  call assert_equal(2, winnr('$'))
endfunction

function! Test_manual_close_suppresses_auto_open() abort
  let g:outliner_auto_open = 1
  execute 'edit' s:md('m1.md', ['# One'])
  call assert_notequal(-1, s:outline_win())
  OutlinerClose
  execute 'edit' s:md('m2.md', ['# Two'])
  call assert_equal(-1, s:outline_win())
  OutlinerToggle
  call assert_notequal(-1, s:outline_win())
endfunction

function! Test_outline_is_not_listed() abort
  execute 'edit' s:md('n.md', ['# One'])
  OutlinerOpen
  call assert_equal(0, getbufinfo(bufnr('^Outliner$'))[0].listed)
endfunction

function! Test_closes_when_source_buffer_is_deleted() abort
  let g:outliner_auto_open = 0
  execute 'edit' s:md('o.md', ['# One'])
  OutlinerOpen
  bwipeout! o.md
  call assert_equal(-1, s:outline_win())
  call assert_equal(1, winnr('$'))
endfunction

function! Test_closes_when_source_buffer_is_bdeleted() abort
  execute 'edit' s:md('o2.md', ['# One'])
  OutlinerOpen
  call assert_notequal(-1, s:outline_win())
  bdelete
  call assert_equal(-1, s:outline_win())
  call assert_equal(1, winnr('$'))
endfunction

function! Test_closes_when_source_buffer_is_bdeleted_with_auto_open() abort
  let g:outliner_auto_open = 1
  execute 'edit' s:md('o3.md', ['# One'])
  call assert_notequal(-1, s:outline_win())
  " The replacement buffer is not markdown, so the outline must not linger.
  enew
  bdelete o3.md
  call assert_equal(-1, s:outline_win())
endfunction

function! Test_outline_follows_to_next_markdown_after_bdelete() abort
  let g:outliner_auto_open = 1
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
  OutlinerOpen
  bdelete o5a.md
  call assert_notequal(-1, s:outline_win())
endfunction

function! Test_close_of_text_window_keeps_vim_open() abort
  execute 'edit' s:md('q1.md', ['# One'])
  OutlinerOpen
  close
  call assert_equal(-1, s:outline_win())
  call assert_equal(1, winnr('$'))
endfunction

function! s:tex(name, lines) abort
  execute 'edit' s:md(a:name, a:lines)
  setfiletype tex
endfunction

function! Test_tex_headers() abort
  call s:tex('a.tex', [
    \ '\documentclass{article}', '\begin{document}',
    \ '\section{Intro}', 'text',
    \ '\subsection*{Aims \emph{and} Scope}\label{aims}',
    \ '% \section{Commented out}',
    \ '\begin{verbatim}', '\section{In verbatim}', '\end{verbatim}',
    \ '\subsubsection[Short]{Deep \& Narrow}',
    \ '\section{Nested {braces} here} % trailing comment',
    \ '\end{document}'])
  OutlinerOpen
  call assert_equal(['Press ? for help', '', 'Intro', '  Aims and Scope', '    Deep & Narrow', 'Nested {braces} here'],
    \ s:outline_lines())
endfunction

function! Test_tex_indent_follows_nesting() abort
  call s:tex('b.tex', ['\chapter{One}', '\section{Two}', '\chapter{Three}'])
  OutlinerOpen
  call assert_equal(['One', '  Two', 'Three'], s:outline_lines()[2:])
  OutlinerClose
  call s:tex('b2.tex', ['\section{Two}', '\subsection{Sub}'])
  OutlinerOpen
  call assert_equal(['Two', '  Sub'], s:outline_lines()[2:])
  OutlinerClose
  " A skipped level leaves no gap.
  let g:outliner_tex_headers = {'paragraph': 6}
  call s:tex('b3.tex', ['\section{Two}', '\paragraph{Para}'])
  OutlinerOpen
  call assert_equal(['Two', '  Para'], s:outline_lines()[2:])
endfunction

function! Test_tex_paragraph_nests_under_its_own_section() abort
  let g:outliner_tex_headers = {'paragraph': 6}
  call s:tex('b4.tex', ['\section{A}', '\paragraph{P}', '\section{B}', '\subsection{S}', '\subsubsection{T}'])
  OutlinerOpen
  call assert_equal(['A', '  P', 'B', '  S', '    T'], s:outline_lines()[2:])
endfunction

function! Test_tex_jump_goes_to_command_line() abort
  call s:tex('c.tex', ['\begin{document}', 'x', '\section{Intro}', 'y', '\subsection{Detail}'])
  OutlinerOpen
  OutlinerFocus
  call cursor(4, 1)
  execute "normal \<CR>"
  call assert_equal(5, line('.'))
endfunction

function! Test_tex_custom_header_commands() abort
  let g:outliner_tex_headers = {'frametitle': 4, 'mysection': 3}
  call s:tex('d.tex', ['\section{A}', '\frametitle{Slide}', '\mysection{Mine}'])
  OutlinerOpen
  call assert_equal(['A', '  Slide', 'Mine'], s:outline_lines()[2:])
endfunction

function! Test_tex_paragraph_is_off_by_default() abort
  call s:tex('e0.tex', ['\section{A}', '\paragraph{Goal.}', '\subsection{B}'])
  OutlinerOpen
  call assert_equal(['A', '  B'], s:outline_lines()[2:])
endfunction

function! Test_tex_header_can_be_disabled_with_zero() abort
  let g:outliner_tex_headers = {'subsection': 0}
  call s:tex('e.tex', ['\section{A}', '\subsection{Hidden}', '\subsubsection{B}'])
  OutlinerOpen
  call assert_equal(['A', '  B'], s:outline_lines()[2:])
endfunction

function! Test_tex_config_change_applies_on_refresh() abort
  let g:outliner_tex_headers = {'paragraph': 6}
  call s:tex('f.tex', ['\section{A}', '\paragraph{P}'])
  OutlinerOpen
  call assert_equal(['A', '  P'], s:outline_lines()[2:])
  let g:outliner_tex_headers = {}
  OutlinerRefresh
  call assert_equal(['A'], s:outline_lines()[2:])
endfunction

function! Test_tex_without_headers() abort
  call s:tex('g.tex', ['\documentclass{article}', 'no sections'])
  OutlinerOpen
  call assert_equal(['Press ? for help', '', 'No headers found'], s:outline_lines())
endfunction

function! Test_filetypes_option_turns_tex_off() abort
  let g:outliner_filetypes = ['markdown']
  call s:tex('h.tex', ['\section{A}'])
  OutlinerOpen
  call assert_equal(-1, s:outline_win())
endfunction

function! Test_outline_switches_between_markdown_and_tex() abort
  let g:outliner_auto_open = 1
  execute 'edit' s:md('i1.md', ['# Markdown head'])
  call assert_equal(['Press ? for help', '', 'Markdown head'], s:outline_lines())
  call s:tex('i2.tex', ['\section{Tex head}'])
  call assert_equal(['Press ? for help', '', 'Tex head'], s:outline_lines())
endfunction

function! Test_markdown_outline_works_for_any_file_name() abort
  let g:outliner_auto_open = 1
  execute 'edit' s:md('notes.txt', ['# Titled'])
  setfiletype markdown
  OutlinerOpen
  call assert_equal(['Press ? for help', '', 'Titled'], s:outline_lines())
endfunction

function! Test_non_markdown_buffer_is_ignored() abort
  execute 'edit' s:md('p.txt', ['# One'])
  OutlinerOpen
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
