# coding: utf-8
require 'open3'
require 'godigo/cui'
module Godigo::Commands
  class SessionCommand < Godigo::Cui
    def option_parser
      opts = OptionParser.new do |opt|
      opt.banner = <<-"EOS".unindent
NAME
  #{program_name} - Manage machine sessions and synchronize files

SYNOPSIS
  godigo-session start [--message TEXT] [--open] [--verbose]
  godigo-session stop [--verbose]
  godigo-session sync [--verbose]
  godigo-session-start [--message TEXT] [--verbose]
  godigo-session-stop [--verbose]
  godigo-session-sync [--verbose]

DESCRIPTION
  Configure the machine and server in ~/.godigorc.

  start
    Start a session. If a session is open, confirm whether to close it
    and start another. Run :after_start_command if configured. On systems
    other than macOS, run tepra to print a label. The godigo-session-start
    shortcut also enables --open.

  stop
    Close the active session, run :after_stop_command if configured,
    and start synchronization. If no session is open, do nothing.

  sync
    Run :before_sync_command if configured, then check for checkpoint.org
    in :src_path. Confirm the copy to run rsync over SSH. The --delete
    option removes files from :dst_path that are absent from :src_path.
    Use a dedicated destination and check both paths before confirming.

CONFIGURATION
  Example ~/.godigorc (YAML)

  :uri_machine: https://example.org/machine/
  :machine: MACHINE-1
  :src_path: /path/to/source/
  :dst_path: user@example.org:/backup/MACHINE-1/
  :rsync_path: rsync
  :ssh_path: ssh
  :assume_yes: false

  Create checkpoint.org in the source directory and make sure the remote
  directory is writable. On Windows, specify compatible rsync and SSH
  executables, for example C:/msys64/usr/bin/rsync and C:/msys64/usr/bin/ssh.
  Set :assume_yes to true to approve hooks and file transfers automatically.
  Replacing an open session still requires confirmation.

OPTIONS
EOS
      opt.on("-v", "--[no-]verbose", "Show session details and log requests to stderr") {|v| OPTS[:verbose] = v}
      opt.on("-m", "--message", "Use the next positional argument as the session description on start") {|v| OPTS[:message] = v}
      opt.on("-o", "--open", "Open the machine page after starting a session (macOS or Windows)") {|v| OPTS[:web] = v}
      end
      opts
    end

    def get_machine
      MachineTimeClient::Machine.instance
    end

    def open_browser
      machine = get_machine
      url = "http://database.misasa.okayama-u.ac.jp/machine/machines/#{machine.id}"
      if RUBY_PLATFORM.downcase =~ /mswin(?!ce)|mingw|bccwin/
      system("start #{url}")
      elsif RUBY_PLATFORM.downcase =~ /cygwin/
      system("cygstart #{url}")
      elsif RUBY_PLATFORM.downcase =~ /darwin/
      system("open #{url}")
      else
      raise
      end
    end

    def print_label(session)
      if RUBY_PLATFORM.downcase !~ /darwin/
      cmd = "tepra print #{session.global_id},#{session.name}"
      Open3.popen3(cmd) do |stdin, stdout, stderr|
        err = stderr.read
        unless err.blank?
          p err
        end
      end
      # system("tepra-duplicate")
      # system("perl -S tepra-duplicate")
      end
    end

    def start_session
      machine = get_machine
      if machine.is_running?
        stdout.print "An open session |#{machine.name}| exists.  Do you want to close and start a new session? [Y/n] "
        answer = (stdin.gets)[0].downcase
        if answer == "y" or answer == "\n"
          machine.stop
          machine.start
          after_start
        else
          exit
        end
      else
        machine.start
        after_start
      end
      session = machine.current_session
      print_label session
      if OPTS[:message]
        message = argv.shift
        if message
          session.description = message
          session.save
        end
      end
      stdout.puts session if OPTS[:verbose]

      if OPTS[:web]
        open_browser
      end
    end

    def stop_session
      machine = get_machine
      if machine.is_running?
        session = machine.current_session
        stdout.puts session if OPTS[:verbose]
        machine.stop
        stdout.puts "Session closed"
        after_stop
        sync_session
      end
    end

    def config
      MachineTimeClient.config
    end

    def checkpoint
      _path = get_src_path.clone
        #   if RUBY_PLATFORM.downcase =~ /mswin(?!ce)|mingw|bccwin/
      if platform =~ /mswin(?!ce)|mingw|bccwin/ # when Ruby is on Windows-NT (mingw) not on Cygwin
      # _path = _path.gsub(/\/cygdrive\/c\/Users/,"C:/Users")
      # _path = _path.gsub!(/\//,"\\")
      # _path.gsub!("/cygdrive/c/Users","C:/Users")
      _path.gsub!("/cygdrive/c","C:")
      _path.gsub!("/cygdrive/d","d:")
      _path.gsub!("/cygdrive/e","e:")
      _path.gsub!("/cygdrive/f","F:")
      _path.gsub!("/cygdrive/g","G:")
      _path.gsub!("/cygdrive/t","T:")
      _path.gsub!("/cygdrive/u","U:")
      _path.gsub!("/cygdrive/v","V:")
      _path.gsub!("/cygdrive/x","X:")
      _path.gsub!("/cygdrive/y","Y:")
      _path.gsub!("/cygdrive/z","Z:")
      end
      File.join(_path, 'checkpoint.org')
    end

    def get_value_from_config(key, val = nil)
      if config.has_key?(key)
        val = config[key]
      elsif config.has_key?(key.to_s)
        val = config[key.to_s]
      end
      val
    end

    def get_dst_path
        #    dst_path: falcon@itokawa.misasa.okayama-u.ac.jp:/home/falcon/deleteme.d
      if config.has_key?(:dst_path)
      _path = config[:dst_path]
      elsif config.has_key?('dst_path')
      _path = config['dst_path']
      end
      unless _path
      raise "Machine configuration file |#{MachineTimeClient.pref_path}| does not have parameter |dst_path|.  Put a line such like |dst_path: falcon@archive.misasa.okayama-u.ac.jp:/backup/mymachine/sync|."
      end
      _path
    end

    def get_src_path
        #    src_path: C:/Users/dream/Desktop/deleteme.d
      if config.has_key?(:src_path)
        _path = config[:src_path]
      elsif config.has_key?('src_path')
        _path = config['src_path']
      end
      unless _path
        raise "Machine configuration file |#{MachineTimeClient.pref_path}| does not have parameter |src_path|.  Put a line such like |src_path: C:/Users/dream/Desktop/deleteme.d|."
      end
      _path
    end

    def get_rsync_path
      if config.has_key?(:rsync_path)
        _path = config[:rsync_path]
      elsif config.has_key?('rsync_path')
        _path = config['rsync_path']
      end
      unless _path
        raise "Machine configuration file |#{MachineTimeClient.pref_path}| does not have parameter |rsync_path|.  Put a line such like |rsync_path: C:/msys64/usr/bin/rsync|."
      end
      _path
    end

    def get_ssh_path
      if config.has_key?(:ssh_path)
        _path = config[:ssh_path]
      elsif config.has_key?('ssh_path')
        _path = config['ssh_path']
      end
      unless _path
        raise "Machine configuration file |#{MachineTimeClient.pref_path}| does not have parameter |ssh_path|.  Put a line such like |ssh_path: C:/msys64/usr/bin/ssh|."
      end
      _path
    end

    def get_answer_yes
      if config.has_key?(:assume_yes)
        _v = config[:assume_yes]
      elsif config.has_key?('assume_yes')
        _v = config['assume_yes']
      end
      unless _v
        _v = false
      end
      _v
    end

    def checkpoint_exists?
      File.exists? checkpoint
    end


    def execute_cmd_unless_answer_no(cmd)
      stdout.print "Are you sure you want to run #{cmd}? [Y/n] "
      if get_answer_yes
        answer = "y"
      else
        answer = (stdin.gets)[0].downcase
      end
      unless answer == "n"
        stdout.print "--> I issued |#{cmd}|"
        system_execute(cmd)
      end
    end

    def after_start
      cmd = get_value_from_config(:after_start_command)
      execute_cmd_unless_answer_no(cmd) if cmd
    end

    def before_sync
      cmd = get_value_from_config(:before_sync_command)
      execute_cmd_unless_answer_no(cmd) if cmd
    end

    def after_stop
      cmd = get_value_from_config(:after_stop_command)
      execute_cmd_unless_answer_no(cmd) if cmd
    end

    def sync_command
      dst_path = get_dst_path
      src_path = get_src_path
      rsync_path = get_rsync_path
      ssh_path = get_ssh_path
      cmd = "cd "
      if src_path =~ /[A-Z]\:/ # when path include drive letter
        cmd += "/d #{src_path} && "
      else
        cmd = "cd #{src_path} && "
      end
      cmd = cmd + "#{rsync_path} --recursive --links --times --group --owner --devices --specials --verbose --verbose --verbose --progress --human-readable --delete --chmod=u+rwx -e #{ssh_path} ./ #{dst_path}" # -a == -rlptgoD
    end

    def sync_session
      before_sync
      dst_path = get_dst_path
      src_path = get_src_path
      raise "Could not find checkpoint file in #{checkpoint}." unless checkpoint_exists?
      stdout.print "Are you sure you want to copy #{src_path} to #{dst_path}? [Y/n] "
      if get_answer_yes
        answer = "y"
      else
        answer = (stdin.gets)[0].downcase
      end
      unless answer == "n"
          cmd = sync_command
          stdout.print "--> I issued |#{cmd}|"
          system_execute(cmd)
        end
    end

    def execute
      subcommand =  argv.shift.downcase unless argv.empty?
      if subcommand =~ /start/
        start_session
      elsif subcommand =~ /stop/
        stop_session
      elsif subcommand =~ /sync/
        sync_session
      else
      raise "invalid command!"
      end
    end
  end
end
