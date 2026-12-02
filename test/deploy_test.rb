# frozen_string_literal: true

require 'fileutils'
require 'minitest/autorun'
require 'open3'
require 'rbconfig'
require 'tmpdir'

# Exercises the public Rake tasks against a temporary document tree.
# latexmk is a stub on PATH, so the test checks orchestration rather than
# TeX Live. Set DOCBLD_REAL_LATEX=1 to compile one real document.
class DeployTest < Minitest::Test
  REPO = File.expand_path('..', __dir__)
  RAKEFILE = File.join(REPO, 'Rakefile')

  def setup
    @dir = Dir.mktmpdir('docbld-')
    @bin = File.join(@dir, 'bin')
    @log = File.join(@dir, 'latexmk.log')
    FileUtils.mkdir_p @bin
    write_executable 'latexmk', <<~SH
      #!/bin/sh
      echo "LATEX TRANSCRIPT"
      printf '%s\\n' "$*" >> "$DOCBLD_LATEXMK_LOG"
      src=
      for arg in "$@"; do
        case "$arg" in
          *.texx) src=$arg ;;
        esac
      done
      if [ -z "$src" ]; then
        echo "latexmk stub: no .texx argument" >&2
        exit 2
      fi
      printf '%%PDF-1.4\\n' > "${src%.texx}.pdf"
      exit 0
    SH
  end

  def teardown
    FileUtils.remove_entry @dir if @dir && File.directory?(@dir)
  end

  def test_deploy_invokes_latexmk_once_and_publishes_the_pdf
    write_texx 'my docs/note.texx'

    stdout, status = rake('deploy')

    assert status.success?, stdout
    assert_equal ['-pdf -synctex=1 -verbose -file-line-error -cd my docs/note.texx'], latexmk_calls
    refute_match(/LATEX TRANSCRIPT/, stdout)
    refute File.exist?(File.join(@dir, 'my docs/note.pdf'))
    assert File.exist?(File.join(@dir, '_build/my docs/note.pdf'))
    refute File.exist?(File.join(@dir, '_build/note.pdf'))
    assert_match(/Distribution to _build has completed\./, stdout)
  end

  def test_deploy_keeps_pdfs_that_share_a_basename
    write_texx 'a/note.texx'
    write_texx 'b/note.texx'

    stdout, status = rake('deploy')

    assert status.success?, stdout
    assert_equal 2, latexmk_calls.size
    assert File.exist?(File.join(@dir, '_build/a/note.pdf'))
    assert File.exist?(File.join(@dir, '_build/b/note.pdf'))
    refute File.exist?(File.join(@dir, 'a/note.pdf'))
    refute File.exist?(File.join(@dir, 'b/note.pdf'))
  end

  def test_deploy_fails_when_the_pdf_is_missing
    write_texx 'note.texx'
    write_executable 'latexmk', <<~'SH'
      #!/bin/sh
      exit 0
    SH

    stdout, status = rake('deploy')

    refute status.success?, stdout
    refute_match(/Distribution to _build has completed\./, stdout)
  end

  def test_deploy_fails_when_latexmk_fails
    write_texx 'note.texx'
    write_executable 'latexmk', <<~'SH'
      #!/bin/sh
      echo "LATEX TRANSCRIPT"
      echo "latexmk failed" >&2
      exit 1
    SH

    stdout, status = rake('deploy')

    refute status.success?, stdout
    assert_match(/LATEX TRANSCRIPT/, stdout)
    assert_match(/latexmk failed/, stdout)
    refute_match(/Distribution to _build has completed\./, stdout)
    assert_empty Dir.glob(File.join(@dir, '_build', '**', '*.pdf'))
  end

  def test_deploy_builds_every_document_when_one_latexmk_fails
    write_texx 'a/bad.texx'
    write_texx 'b/good.texx'
    write_executable 'latexmk', <<~'SH'
      #!/bin/sh
      printf '%s\n' "$*" >> "$DOCBLD_LATEXMK_LOG"
      src=
      for arg in "$@"; do
        case "$arg" in
          *.texx) src=$arg ;;
        esac
      done
      case "$src" in
        *bad.texx)
          echo "BAD TRANSCRIPT"
          echo "latexmk failed" >&2
          exit 1
          ;;
      esac
      echo "GOOD TRANSCRIPT"
      printf '%PDF-1.4\n' > "${src%.texx}.pdf"
      exit 0
    SH

    stdout, status = rake('deploy')

    refute status.success?, stdout
    assert_equal 2, latexmk_calls.size
    assert_match(/BAD TRANSCRIPT/, stdout)
    assert_match(/latexmk failed/, stdout)
    refute_match(/GOOD TRANSCRIPT/, stdout)
    refute_match(/Distribution to _build has completed\./, stdout)
    assert File.exist?(File.join(@dir, '_build/b/good.pdf'))
    refute File.exist?(File.join(@dir, '_build/a/bad.pdf'))
    refute File.exist?(File.join(@dir, 'b/good.pdf'))
  end

  def test_texx_builds_every_document_when_one_latexmk_fails
    write_texx 'a/bad.texx'
    write_texx 'b/good.texx'
    write_executable 'latexmk', <<~'SH'
      #!/bin/sh
      printf '%s\n' "$*" >> "$DOCBLD_LATEXMK_LOG"
      src=
      for arg in "$@"; do
        case "$arg" in
          *.texx) src=$arg ;;
        esac
      done
      case "$src" in
        *bad.texx)
          echo "latexmk failed" >&2
          exit 1
          ;;
      esac
      printf '%PDF-1.4\n' > "${src%.texx}.pdf"
      exit 0
    SH

    stdout, status = rake('texx')

    refute status.success?, stdout
    assert_equal 2, latexmk_calls.size
    assert File.exist?(File.join(@dir, 'b/good.pdf'))
    refute File.exist?(File.join(@dir, 'a/bad.pdf'))
  end

  def test_docx_compiles_through_htlatex_and_pandoc
    write_texx 'my docs/note.texx'
    write_docx_stubs

    stdout, status = rake('docx')

    assert status.success?, stdout
    assert File.exist?(File.join(@dir, 'my docs/note.docx'))
    assert_match(/<p>x<\/p>/, File.read(File.join(@dir, 'my docs/note.html')))
  end

  def test_docx_fails_when_pandoc_fails
    write_texx 'note.texx'
    write_docx_stubs(pandoc_status: 1)

    stdout, status = rake('docx')

    refute status.success?, stdout
    assert_match(/pandoc failed/, stdout)
    refute File.exist?(File.join(@dir, 'note.docx'))
  end

  def test_docx_builds_every_document_when_one_pandoc_fails
    write_texx 'a/bad.texx'
    write_texx 'b/good.texx'
    write_executable 'htlatex', <<~'SH'
      #!/bin/sh
      src=
      for arg in "$@"; do
        case "$arg" in
          *.texx) src=$arg ;;
        esac
      done
      printf '<p>x</p>\n' > "${src%.texx}.html"
      exit 0
    SH
    write_executable 'pandoc', <<~'SH'
      #!/bin/sh
      out=
      prev=
      for arg in "$@"; do
        if [ "$prev" = "-o" ]; then
          out=$arg
        fi
        prev=$arg
      done
      case "$out" in
        *bad.docx)
          echo "pandoc failed" >&2
          exit 1
          ;;
      esac
      printf 'docx\n' > "$out"
      exit 0
    SH

    stdout, status = rake('docx')

    refute status.success?, stdout
    assert_match(/pandoc failed/, stdout)
    assert File.exist?(File.join(@dir, 'a/bad.html'))
    assert File.exist?(File.join(@dir, 'b/good.html'))
    assert File.exist?(File.join(@dir, 'b/good.docx'))
    refute File.exist?(File.join(@dir, 'a/bad.docx'))
  end

  def test_real_latexmk_compiles_a_document
    skip 'set DOCBLD_REAL_LATEX=1 to compile with the system latexmk' unless ENV['DOCBLD_REAL_LATEX'] == '1'
    skip 'latexmk is not installed' unless system_latexmk

    write_texx 'hello.texx', <<~'TEX'
      \documentclass{article}
      \begin{document}
      hello
      \end{document}
    TEX

    stdout, status = Open3.capture2e(
      { 'PATH' => ENV.fetch('PATH') },
      RbConfig.ruby, '-S', 'rake', '--rakefile', RAKEFILE, 'deploy',
      chdir: @dir
    )

    assert status.success?, stdout
    published = File.join(@dir, '_build/hello.pdf')
    assert File.exist?(published), stdout
    refute_empty File.binread(published)
  end

  private

  def write_texx(relative_path, body = "\\documentclass{article}\\begin{document}x\\end{document}\n")
    path = File.join(@dir, relative_path)
    FileUtils.mkdir_p File.dirname(path)
    File.write(path, body)
  end

  def write_executable(name, body)
    path = File.join(@bin, name)
    File.write(path, body)
    FileUtils.chmod(0o755, path)
  end

  def write_docx_stubs(pandoc_status: 0)
    write_executable 'htlatex', <<~'SH'
      #!/bin/sh
      src=
      for arg in "$@"; do
        case "$arg" in
          *.texx) src=$arg ;;
        esac
      done
      if [ -z "$src" ]; then
        echo "htlatex stub: no .texx argument" >&2
        exit 2
      fi
      printf '<p>x</p>\n' > "${src%.texx}.html"
      exit 0
    SH
    write_executable 'pandoc', <<~SH
      #!/bin/sh
      out=
      prev=
      for arg in "$@"; do
        if [ "$prev" = "-o" ]; then
          out=$arg
        fi
        prev=$arg
      done
      if [ -z "$out" ]; then
        echo "pandoc stub: no -o argument" >&2
        exit 2
      fi
      if [ #{pandoc_status} -ne 0 ]; then
        echo "pandoc failed" >&2
        exit #{pandoc_status}
      fi
      printf 'docx\\n' > "$out"
      exit 0
    SH
  end

  def rake(*tasks)
    Open3.capture2e(
      { 'PATH' => "#{@bin}:#{ENV.fetch('PATH')}", 'DOCBLD_LATEXMK_LOG' => @log },
      RbConfig.ruby, '-S', 'rake', '--rakefile', RAKEFILE, *tasks,
      chdir: @dir
    )
  end

  def latexmk_calls
    return [] unless File.exist?(@log)

    File.read(@log).lines.map(&:chomp).reject(&:empty?)
  end

  def system_latexmk
    ENV.fetch('PATH').split(':').each do |directory|
      candidate = File.join(directory, 'latexmk')
      return candidate if File.executable?(candidate) && candidate != File.join(@bin, 'latexmk')
    end
    nil
  end
end
