# File Automation Bot

A simple Ruby bot that automatically organizes, renames, and deduplicates files in real-time.

## 🚀 Quick Start

### Run the Bot
```bash
ruby bot_standalone.rb
```

### Stop the Bot
Press `Ctrl+C`

## 📂 How It Works

1. **Drop files** in the `watched/` folder
2. **Wait 2-3 seconds**
3. **Files are automatically:**
   - Checked for duplicates (MD5 hash)
   - Renamed (lowercase, no spaces, timestamp added)
   - Organized by type into `sorted/` subfolders
   - Logged

## 📁 File Categories

Files are sorted into these folders:

- **Images/** - jpg, jpeg, png, gif, bmp, webp, svg, ico
- **Documents/** - pdf, doc, docx, txt, odt, rtf, md
- **Videos/** - mp4, mov, avi, mkv, wmv, flv
- **Audio/** - mp3, wav, flac, aac, ogg, m4a
- **Spreadsheets/** - xls, xlsx, csv, ods
- **Archives/** - zip, tar, gz, rar, 7z
- **Code/** - rb, py, js, ts, html, css, json, xml, yml, yaml, sh
- **Others/** - everything else

## ⚙️ Commands

```bash
# Start the bot
ruby bot_standalone.rb

# Test mode (no changes)
ruby bot_standalone.rb --dry-run

# Process all files once then exit
ruby bot_standalone.rb --scan

# Show help
ruby bot_standalone.rb --help
```

## 🎨 Example

**Before:**
```
watched/
  My Photo.JPG
  report 2024.pdf
  video file.mp4
```

**After:**
```
sorted/
  Images/
    myphoto_20260507_143022.jpg
  Documents/
    report2024_20260507_143023.pdf
  Videos/
    videofile_20260507_143024.mp4
```

## ⚙️ Configuration

Edit `config.yml` to customize:

### Watch Multiple Folders
```yaml
watch_directories:
  - "./watched"
  - "C:/Users/USER/Downloads"
```

### Rename Settings
```yaml
rename:
  enabled: true
  add_timestamp: true
  lowercase: true
  replace_spaces_with: "_"
  remove_special_characters: true
```

### Duplicate Handling
```yaml
duplicates:
  enabled: true
  action: "move"  # Options: move, delete, log_only
  duplicates_folder: "./sorted/Duplicates"
```

## 📊 Logs

Activity logs are saved in `logs/bot_YYYY-MM-DD.log`

## 🔧 Troubleshooting

### Permission Errors
If you see "Permission denied" errors:
- File might still be downloading
- File might be open in another program
- Check file permissions
- The bot will skip the file and continue

### Files Not Processing
- Make sure the bot is running
- Check that files are in `watched/` folder
- Wait 2-3 seconds (polling interval)
- Check logs for errors

## 📖 Documentation

- **STATUS.txt** - Current bot status
- **RUNNING.md** - Detailed usage guide
- **FIXES_APPLIED.md** - Recent improvements
- **config.yml** - Configuration options

## 🎯 Project Structure

```
file-automation-bot/
├── bot_standalone.rb    # Main bot (run this!)
├── config.yml           # Configuration
├── README.md            # This file
├── watched/             # Drop files here
├── sorted/              # Organized files
│   ├── Images/
│   ├── Documents/
│   ├── Videos/
│   └── ...
└── logs/                # Activity logs
```

## ✨ Features

✅ Real-time file watching (polling-based)  
✅ Smart organization by file type  
✅ Intelligent renaming  
✅ Duplicate detection (MD5)  
✅ Comprehensive logging  
✅ Dry-run mode  
✅ Graceful error handling  
✅ No external dependencies (pure Ruby)

## 📝 Requirements

- Ruby 3.0 or higher
- No external gems required!

## 🎉 That's It!

Just run `ruby bot_standalone.rb` and start dropping files in the `watched/` folder!
