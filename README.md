# Godigo

Godigo starts and stops sessions on a [MachineTime](https://github.com/misasa/machine_time)
server and synchronizes local files to a remote directory over SSH.

## Requirements

The gem requires Ruby 2.6 or later. CI targets Ruby 2.6.10, 2.7.8, 3.2, 3.3, 3.4 and 4.0.

**Known limitation on Ruby 3.2 and later:** the checkpoint check calls
`File.exists?`, which is no longer available. Synchronization fails at this
step, including after `stop` has already closed an active session.

Starting a session on platforms other than macOS calls the
[tepra](https://github.com/misasa/tepra) command to print a label.
Synchronization requires [rsync](https://rsync.samba.org/) and SSH.
On Windows, use compatible executables from the same MSYS2 installation.
Run `where rsync` and `where ssh` to check your PATH.

## Installation

From a checkout, run `bundle install` and prefix commands with `bundle exec`.
Bundler fetches [machine_time_client v1.1.1](https://github.com/misasa/machine_time_client/releases/tag/v1.1.1)
from GitHub.

To install a published gem outside Bundler, first install machine_time_client
and its dependencies. Then download a Godigo release and verify its SHA-256
checksum with the included script. For example, once v1.3.1 is published, run

```sh
script/download_release.sh --version 1.3.1 --output-dir pkg/download
gem install ./pkg/download/godigo-1.3.1.gem
```

Omit `--version` to download the latest stable release. The script refuses
to overwrite existing files. See `script/download_release.sh --help` for
optional deployment via SSH.

## Usage

Run `godigo-session --help` for a sample YAML configuration. Set
`:uri_machine` and `:machine` in `~/.godigorc` before starting a session.

| Command | Behavior |
| --- | --- |
| `godigo-session start -m "Calibration"` | Start a session and save a description. |
| `godigo-session-start` | Run `start --open` to open the machine page on macOS or Windows. |
| `godigo-session stop` or `godigo-session-stop` | Close an active session and then sync. Do nothing if no session is open. |
| `godigo-session sync` or `godigo-session-sync` | Copy the contents of the source directory to the destination. |

**Sync uses rsync with `--delete`.** Files at the destination that are
absent from the source can be deleted. Use a dedicated destination.
Configure `:src_path`, `:dst_path`, `:rsync_path` and `:ssh_path`, then
place a file named `checkpoint.org` in the source directory. Leave
`:assume_yes` false to review transfers and configured commands.

## Development

```sh
bundle install
bundle exec rspec
bundle exec rake build
bundle exec ruby script/verify_package.rb
```

GitHub Actions tests pull requests to master and builds a verified gem
artifact. A matching `vVERSION` tag on a commit in master triggers a GitHub
Release with the gem and its SHA-256 checksum. The workflow verifies the
uploaded files before publishing the draft.

## License

[GNU GPL version 3 or later](LICENSE.txt)
