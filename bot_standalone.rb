#!/usr/bin/env ruby

# STANDALONE FILE AUTOMATION BOT
# Uses only Ruby standard library - no external gems required!

require 'yaml'
require 'fileutils'
require 'digest'
require 'optparse'
require 'logger'

class SimpleBot
  VERSION = '1.0.0-standalone'
  
  def initialize
    @options = parse_options
    @config = load_config
    @logger = setup_logger
    @file_hashes = {}
    print_banner
  end
  
  def run
    create_directories
    
    if @options[:scan]
      perform_scan
      exit 0
    end
    
    if @options[:dry_run]
      puts "\n[DRY RUN MODE] No files will be modified\n".upcase
    end
    
    start_watching
  end
  
  private
  
  def parse_options
    options = { scan: false, dry_run: false, config: 'config.yml' }
    
    OptionParser.new do |opts|
      opts.banner = "Usage: ruby bot_standalone.rb [options]"
      opts.on('--scan', 'Process all files once then exit') { options[:scan] = true }
      opts.on('--dry-run', 'Simulate without changes') { options[:dry_run] = true }
      opts.on('--config PATH', 'Config file path') { |p| options[:config] = p }
      opts.on('-h', '--help', 'Show help') { puts opts; exit }
    end.parse!
    
    options
  end
  
  def load_config
    YAML.safe_load(File.read(@options[:config]), permitted_classes: [Symbol], symbolize_names: true)
  rescue => e
    puts "Error loading config: #{e.message}"
    exit 1
  end
  
  def setup_logger
    log_dir = @config[:logging][:log_directory]
    FileUtils.mkdir_p(log_dir) unless Dir.exist?(log_dir)
    
    log_file = File.join(log_dir, "bot_#{Time.now.strftime('%Y-%m-%d')}.log")
    logger = Logger.new(log_file)
    logger.level = Logger::INFO
    logger
  end
  
  def print_banner
    puts "\n" + "=" * 60
    puts "  FILE AUTOMATION BOT v#{VERSION}"
    puts "=" * 60
    puts "  Watch: #{@config[:watch_directories].join(', ')}"
    puts "  Output: #{@config[:output_directory]}"
    puts "  Mode: #{@options[:dry_run] ? 'DRY RUN' : 'LIVE'}"
    puts "=" * 60 + "\n"
  end
  
  def create_directories
    dirs = [@config[:output_directory], @config[:logging][:log_directory]]
    dirs += @config[:watch_directories]
    
    dirs.each do |dir|
      FileUtils.mkdir_p(dir) unless Dir.exist?(dir)
    end
    
    # Create category folders
    @config[:organize][:rules].keys.each do |category|
      cat_dir = File.join(@config[:output_directory], category.to_s.capitalize)
      FileUtils.mkdir_p(cat_dir) unless Dir.exist?(cat_dir)
    end
  end
  
  def start_watching
    log_info "Starting File Automation Bot..."
    log_info "Watching: #{@config[:watch_directories].join(', ')}"
    log_info "Press Ctrl+C to stop"
    
    # Pre-scan existing files in output directory
    prescan_output_directory
    
    # Simple polling-based file watching (no external gem needed)
    watched_files = {}
    
    trap('INT') do
      puts "\n\nShutting down..."
      log_info "Bot stopped by user"
      exit 0
    end
    
    loop do
      @config[:watch_directories].each do |watch_dir|
        next unless Dir.exist?(watch_dir)
        
        Dir.glob(File.join(watch_dir, '*')).each do |file_path|
          next if File.directory?(file_path)
          next if File.basename(file_path).start_with?('.')
          
          file_mtime = File.mtime(file_path).to_i
          
          if !watched_files[file_path] || watched_files[file_path] != file_mtime
            watched_files[file_path] = file_mtime
            
            # Wait a moment to ensure file is fully written
            sleep 0.5
            
            if File.exist?(file_path)
              log_info "New file detected: #{File.basename(file_path)}"
              process_file(file_path)
            end
          end
        end
      end
      
      sleep 2  # Check every 2 seconds
    end
  end
  
  def perform_scan
    log_info "Starting full scan..."
    total = 0
    
    @config[:watch_directories].each do |watch_dir|
      next unless Dir.exist?(watch_dir)
      
      Dir.glob(File.join(watch_dir, '**', '*')).each do |file_path|
        next if File.directory?(file_path)
        next if File.basename(file_path).start_with?('.')
        
        process_file(file_path)
        total += 1
      end
    end
    
    log_info "Scan complete. Processed #{total} files."
  end
  
  def process_file(file_path)
    return unless File.exist?(file_path)
    
    # Wait for file to be fully written and check if we can access it
    unless wait_for_file_ready(file_path)
      log_error "Cannot access file (locked or permission denied): #{File.basename(file_path)}"
      return
    end
    
    original_name = File.basename(file_path)
    
    # Check for duplicates
    if check_duplicate(file_path)
      log_info "Skipped duplicate: #{original_name}"
      return
    end
    
    # Rename
    new_path = rename_file(file_path)
    
    # Organize
    destination = organize_file(new_path)
    
    # Compress if needed
    compress_if_needed(destination)
    
    log_info "Processed: #{original_name}"
    
  rescue => e
    log_error "Error processing #{file_path}: #{e.message}"
  end
  
  def check_duplicate(file_path)
    return false unless @config[:duplicates][:enabled]
    
    hash = Digest::MD5.file(file_path).hexdigest
    
    if @file_hashes[hash]
      handle_duplicate(file_path, @file_hashes[hash])
      return true
    end
    
    @file_hashes[hash] = file_path
    false
  end
  
  def handle_duplicate(file_path, original)
    action = @config[:duplicates][:action]
    log_info "[DUPLICATE] #{File.basename(file_path)} (action: #{action})"
    
    return if @options[:dry_run]
    
    case action
    when 'move'
      dup_folder = @config[:duplicates][:duplicates_folder]
      FileUtils.mkdir_p(dup_folder)
      dest = File.join(dup_folder, File.basename(file_path))
      dest = get_unique_path(dest)
      FileUtils.mv(file_path, dest)
    when 'delete'
      File.delete(file_path)
    end
  end
  
  def rename_file(file_path)
    return file_path unless @config[:rename][:enabled]
    
    base = File.basename(file_path, File.extname(file_path))
    ext = File.extname(file_path)
    
    # Apply transformations
    base = base.gsub(/[^a-z0-9_\-]/i, '') if @config[:rename][:remove_special_characters]
    base = base.gsub(/\s+/, @config[:rename][:replace_spaces_with]) if @config[:rename][:replace_spaces_with]
    base = base.downcase if @config[:rename][:lowercase]
    ext = ext.downcase if @config[:rename][:lowercase]
    
    base = "#{@config[:rename][:prefix]}#{base}" if @config[:rename][:prefix]
    base = "#{base}#{@config[:rename][:suffix]}" if @config[:rename][:suffix]
    
    if @config[:rename][:add_timestamp]
      timestamp = Time.now.strftime(@config[:rename][:timestamp_format])
      base = "#{base}_#{timestamp}"
    end
    
    new_name = "#{base}#{ext}"
    new_path = File.join(File.dirname(file_path), new_name)
    
    return file_path if new_path == file_path
    
    unless @options[:dry_run]
      begin
        File.rename(file_path, new_path)
        log_info "[RENAME] #{File.basename(file_path)} → #{new_name}"
      rescue Errno::EACCES, Errno::EPERM => e
        log_error "[RENAME] Permission denied: #{File.basename(file_path)}"
        return file_path
      end
    end
    
    new_path
  end
  
  def organize_file(file_path)
    return file_path unless @config[:organize][:enabled]
    return file_path unless File.exist?(file_path)
    
    category = determine_category(file_path)
    dest_dir = File.join(@config[:output_directory], category)
    FileUtils.mkdir_p(dest_dir) unless Dir.exist?(dest_dir)
    
    dest_path = File.join(dest_dir, File.basename(file_path))
    dest_path = get_unique_path(dest_path)
    
    unless @options[:dry_run]
      begin
        FileUtils.mv(file_path, dest_path)
        log_info "[ORGANIZE] Moved to #{category}/"
      rescue Errno::EACCES, Errno::EPERM => e
        log_error "[ORGANIZE] Permission denied: #{File.basename(file_path)}"
        return file_path
      rescue => e
        log_error "[ORGANIZE] Error moving file: #{e.message}"
        return file_path
      end
    end
    
    dest_path
  end
  
  def determine_category(file_path)
    ext = File.extname(file_path).downcase.delete('.')
    
    @config[:organize][:rules].each do |category, extensions|
      return category.to_s.capitalize if extensions.map(&:to_s).include?(ext)
    end
    
    'Others'
  end
  
  def compress_if_needed(file_path)
    return unless @config[:compression][:enabled]
    return unless File.exist?(file_path)
    
    size_mb = File.size(file_path).to_f / 1_048_576
    
    if size_mb > @config[:compression][:threshold_mb]
      log_info "[COMPRESS] File is #{size_mb.round(2)} MB (would compress in full version)"
      # Note: ZIP compression requires external gem, skipped in standalone version
    end
  end
  
  def get_unique_path(path)
    return path unless File.exist?(path)
    
    base = File.basename(path, File.extname(path))
    ext = File.extname(path)
    dir = File.dirname(path)
    counter = 1
    
    loop do
      new_path = File.join(dir, "#{base}_#{counter}#{ext}")
      return new_path unless File.exist?(new_path)
      counter += 1
    end
  end
  
  def wait_for_file_ready(file_path, max_attempts = 5)
    attempts = 0
    
    while attempts < max_attempts
      begin
        # Try to open the file exclusively to check if it's accessible
        File.open(file_path, 'r') do |f|
          # Try to get file size to ensure it's readable
          f.stat.size
        end
        
        # Check if we have write permission on the parent directory
        parent_dir = File.dirname(file_path)
        return false unless File.writable?(parent_dir)
        
        # File is ready
        return true
      rescue Errno::EACCES, Errno::EPERM
        # Permission denied - file might be locked
        attempts += 1
        sleep 0.5
      rescue => e
        # Other error
        log_error "Error checking file readiness: #{e.message}"
        return false
      end
    end
    
    false
  end
  
  def prescan_output_directory
    output_dir = @config[:output_directory]
    return unless Dir.exist?(output_dir)
    
    log_info "Pre-scanning output directory..."
    count = 0
    
    Dir.glob(File.join(output_dir, '**', '*')).each do |file_path|
      next if File.directory?(file_path)
      hash = Digest::MD5.file(file_path).hexdigest rescue next
      @file_hashes[hash] = file_path
      count += 1
    end
    
    log_info "Registered #{count} existing files"
  end
  
  def log_info(msg)
    timestamp = Time.now.strftime('%Y-%m-%d %H:%M:%S')
    puts "[#{timestamp}] [INFO] #{msg}"
    @logger.info(msg) if @logger
  end
  
  def log_error(msg)
    timestamp = Time.now.strftime('%Y-%m-%d %H:%M:%S')
    puts "[#{timestamp}] [ERROR] #{msg}"
    @logger.error(msg) if @logger
  end
end

# Run the bot
if __FILE__ == $0
  bot = SimpleBot.new
  bot.run
end
