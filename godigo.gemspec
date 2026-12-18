# coding: utf-8
lib = File.expand_path('../lib', __FILE__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
require 'godigo/version'

Gem::Specification.new do |spec|
  spec.name          = "godigo"
  spec.version       = Godigo::VERSION
  spec.authors       = ["Yusuke Yachi"]
  spec.email         = ["yyachi@misasa.okayama-u.ac.jp"]

  spec.summary       = "Manage machine sessions and synchronize files with rsync"
  spec.homepage      = "https://github.com/misasa/godigo"
  spec.license       = "GPL-3.0-or-later"
  spec.required_ruby_version = ">= 2.6.0"

  spec.files         = Dir["lib/**/*.rb", "exe/godigo-session*"] + %w[README.md LICENSE.txt]
  spec.bindir        = "exe"
  spec.executables   = spec.files.grep(%r{^exe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  spec.add_development_dependency "bundler", ">= 2.4"
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "rspec", "~> 3.13"

  spec.add_dependency "machine_time_client", "~> 1.1", ">= 1.1.1"
  spec.add_dependency "unindent", "~> 1.0"
  spec.add_dependency "open3"
  spec.add_dependency "optparse"
end
