# frozen_string_literal: true

# {{{ Copyright (c) 2025, Gary A. Howard
#     BSD-3-Clause
#     https://github.com/Traap/docbld/blob/master/LICENSE
# ------------------------------------------------------------------------- }}}
# {{{ Required files.

require 'fileutils'
require 'rake'
require 'rake/clean'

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
task deploy: %i[remove_distdir texx copy_files clobber] do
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

desc 'Compile TeX to PDF.'
task texx: PDF_FILES

rule '.pdf' => '.texx' do |t|
  puts "Compiling #{t.name}."
  sh %(latexmk -pdf -synctex=1 -verbose -file-line-error -cd "#{t.source}")
end

# ------------------------------------------------------------------------- }}}
# {{{ Task: docx

desc 'Compile TeX to DOCX.'
task docx: SRC_FILES.ext('.docx')

rule '.docx' => '.texx' do |t|
  puts "Compiling #{t.name}."
  sh %(htlatex "#{t.source}")
  sh %(pandoc "#{t.source.ext('.html')}" -o "#{t.name}")
end

# ------------------------------------------------------------------------- }}}
