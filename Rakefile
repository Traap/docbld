# frozen_string_literal: true

# {{{ Copyright (c) 2025, Gary A. Howard
#     BSD-3-Clause
#     https://github.com/Traap/docbld/blob/master/LICENSE
# ------------------------------------------------------------------------- }}}
# {{{ Required files.

require 'fileutils'
require 'open3'
require 'rake'
require 'rake/clean'

# ------------------------------------------------------------------------- }}}
# {{{ Command failures.
#
# A failing compile is reported and remembered. The file rules keep going
# so every document is attempted. The owning task raises after that pass.

COMMAND_FAILURES = []

def run_command(command)
  stdout, stderr, status = Open3.capture3(command)
  return true if status.success?

  $stderr.print(stdout)
  $stderr.print(stderr)
  COMMAND_FAILURES << "Command failed with status (#{status.exitstatus}): [#{command}]"
  false
end

def raise_on_command_failures
  return if COMMAND_FAILURES.empty?

  raise COMMAND_FAILURES.join("\n")
end

# ------------------------------------------------------------------------- }}}
# {{{ Distribution directory.

DISTDIR = '_build'

# ------------------------------------------------------------------------- }}}
# {{{ File extensions created by latexmk and htlatex.

TMP_FILES = [
  '4ct', '4tc', 'acn', 'acr', 'alg', 'aux', 'bbl', 'blg', 'css', 'dep', 'dvi',
  'docx', 'fdb_latexmk', 'fls', 'glg', 'glo', 'gls', 'glsdefs', 'html', 'idv',
  'ist', 'lg', 'log', 'nav', 'out', 'out.ps', 'src', 'snm', 'synctex.gz', 'toc',
  'tmp', 'xref', 'xwm'
].freeze

# ------------------------------------------------------------------------- }}}
# {{{ Files to compile.

SRC_FILES = Rake::FileList.new('**/*.texx') do |fl|
  TMP_FILES.each do |e|
    CLEAN.include(fl.ext(e))
  end
end

# ------------------------------------------------------------------------- }}}
# {{{ Files to distribute.

PDF_FILES = SRC_FILES.ext('.pdf')
CLOBBER.include(PDF_FILES)

# ------------------------------------------------------------------------- }}}
# {{{ Task: default

desc 'Default deploy task.'
task default: :deploy

# ------------------------------------------------------------------------- }}}
# {{{ Task: deploy

desc "Build and deploy documents to #{DISTDIR} directory."
task deploy: %i[remove_distdir compile_pdfs copy_files clobber] do
  raise_on_command_failures
  puts ''
  puts "Distribution to #{DISTDIR} has completed."
end

# ------------------------------------------------------------------------- }}}
# {{{ Task: remove_distdir

desc "Remove #{DISTDIR} directory."
task :remove_distdir do
  puts "Removing #{DISTDIR}."
  FileUtils.rm_r DISTDIR, force: true, verbose: true
  puts ''
end

# ------------------------------------------------------------------------- }}}
# {{{ Task: copy_files

desc "Copy files to #{DISTDIR}."
task :copy_files do
  puts "\nCopying files to #{DISTDIR}."
  FileUtils.mkdir_p DISTDIR
  PDF_FILES.each do |source|
    destination = File.join(DISTDIR, source)
    unless File.exist?(source)
      COMMAND_FAILURES << "ERROR: #{source} was not copied."
      next
    end

    FileUtils.mkdir_p File.dirname(destination)
    cp source, destination, verbose: true
  end
end

# ------------------------------------------------------------------------- }}}
# {{{ Task: list_files

desc 'List texx files to compile.'
task :list_files do
  puts SRC_FILES
end

# ------------------------------------------------------------------------- }}}
# {{{ Task: texx

# No description, so `rake -T` hides this. deploy publishes after the
# pass. texx raises once that pass is finished.
task compile_pdfs: PDF_FILES

desc 'Compile TeX to PDF.'
task texx: :compile_pdfs do
  raise_on_command_failures
end

rule '.pdf' => '.texx' do |t|
  puts "Compiling #{t.name}."
  run_command %(latexmk -pdf -synctex=1 -verbose -file-line-error -cd "#{t.source}")
end

# ------------------------------------------------------------------------- }}}
# {{{ Task: docx

desc 'Compile TeX to DOCX.'
task docx: SRC_FILES.ext('.docx') do
  raise_on_command_failures
end

rule '.docx' => '.texx' do |t|
  puts "Compiling #{t.name}."
  next unless run_command %(htlatex "#{t.source}")

  run_command %(pandoc "#{t.source.ext('.html')}" -o "#{t.name}")
end

# ------------------------------------------------------------------------- }}}
