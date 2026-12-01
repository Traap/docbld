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
    refute File.exist?(File.join(@dir, 'my docs/note.pdf'))
    published = Dir.glob(File.join(@dir, '_build', '**', '*.pdf'))
    assert_equal 1, published.size, published.inspect
    assert_match(/Distribution to _build has completed\./, stdout)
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
    published = Dir.glob(File.join(@dir, '_build', '**', '*.pdf'))
    assert_equal 1, published.size, published.inspect
    refute_empty File.binread(published.first)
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
