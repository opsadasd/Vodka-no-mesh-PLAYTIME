PASCAL PLAYTIME TRACKER
=======================

This is a separate playtime tracker. It does NOT edit or replace Run-Pascal.cmd.

HOW TO START
1. Extract this folder anywhere on your Windows PC.
2. Double-click Start-Tracker.bat.
3. Leave the tracker running while you play.
4. Start the game by double-clicking Run-Pascal.cmd as usual.

WHAT IT TRACKS
The launcher starts the game using this command:
    vodka.exe run "...\game_scarlett_master.exe" --execute --console series-s

The tracker checks three possible processes every second:
- game_scarlett_master.exe (the game itself)
- vodka.exe when its command line includes game_scarlett_master.exe
- cmd.exe while its command line includes Run-Pascal.cmd

This covers cases where the launcher or runtime owns the running game process,
not just cases where the game executable appears as a separate process.

SYSTEM TRAY
Clicking the window's X hides the tracker in the Windows system tray so it can
continue tracking. Right-click its tray icon and choose Open tracker or Exit
tracker. Do not choose Exit while playing, because tracking stops when the app exits.

SAVED DATA
playtime.json is created beside the tracker and stores your lifetime total,
last session, and last-played date. Keep this file if you move or back up the tracker.

NOTES
- Designed for Windows 10/11; it uses built-in Windows PowerShell and .NET Windows Forms.
- No Python, extra downloads, or changes to your game files are needed.
- Start the tracker before playing for the most accurate session total.
