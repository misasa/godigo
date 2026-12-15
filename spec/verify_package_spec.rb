require 'spec_helper'
require 'bundler'
require 'rubygems/package'
require 'open3'
require 'rbconfig'
require 'tmpdir'
require 'fileutils'

RSpec.describe 'installed package verification' do
  let(:root) { File.expand_path('..', __dir__) }

  around do |example|
    Dir.mktmpdir('godigo-package-spec-') do |directory|
      @directory = directory
      @checkout = File.join(directory, 'checkout')
      FileUtils.mkdir_p(@checkout)
      %w[lib exe script README.md LICENSE.txt godigo.gemspec].each do |path|
        FileUtils.cp_r(File.join(root, path), @checkout)
      end
      example.run
    end
  end

  def build
    Dir.chdir(@checkout) do
      spec = Gem::Specification.load(File.join(root, 'godigo.gemspec')).dup
      yield spec if block_given?
      Gem::Package.build(spec, true)
      File.join(@checkout, spec.file_name)
    end
  end

  def verify(archive)
    Open3.capture3(RbConfig.ruby,
                  File.join(@checkout, 'script/verify_package.rb'), archive, chdir: root)
  end

  it 'loads the installed library and all commands with the Git dependency outside Bundler' do
    stdout, stderr, status = verify(build)
    expect(status.success?).to be(true), stderr
    expect(stdout).to include('PASS archive and installed library')
  end

  {
    'wrong license' => [lambda { |spec| spec.license = 'MIT' }, /license/],
    'wrong Ruby floor' => [lambda { |spec| spec.required_ruby_version = '>= 2.7' }, /Ruby floor/],
    'wrong version' => [lambda { |spec| spec.version = '9.9.9' }, /version/],
    'missing runtime file' => [lambda { |spec| spec.files -= ['lib/godigo/runner.rb'] }, /packaged files/],
    'development file' => [lambda { |spec| spec.files += ['script/verify_release.rb'] }, /packaged files/]
  }.each do |description, (change, error)|
    it "rejects #{description}" do
      _, stderr, status = verify(build(&change))
      expect(status.success?).to be(false)
      expect(stderr).to match(error)
    end
  end

  it 'rejects renamed archives' do
    archive = build
    renamed = File.join(@directory, 'renamed.gem')
    FileUtils.cp(archive, renamed)
    _, stderr, status = verify(renamed)
    expect(status.success?).to be(false)
    expect(stderr).to include('filename')
  end

  it 'rejects archive contents that differ from the checkout' do
    archive = build
    File.open(File.join(@checkout, 'lib/godigo.rb'), 'a') { |file| file.puts '# changed' }
    _, stderr, status = verify(archive)
    expect(status.success?).to be(false)
    expect(stderr).to include('Archive differs from source')
  end

  it 'rejects corrupt archives' do
    archive = build
    File.binwrite(archive, 'not a gem')
    _, _, status = verify(archive)
    expect(status.success?).to be(false)
  end
end
