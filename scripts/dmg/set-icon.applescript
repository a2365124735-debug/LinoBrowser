use framework "AppKit"
use framework "Foundation"
use scripting additions

on run argv
	set imagePath to item 1 of argv
	set targetPath to item 2 of argv
	set img to current application's NSImage's alloc()'s initWithContentsOfFile:imagePath
	if img is missing value then error "Could not load icon image: " & imagePath
	set ok to current application's NSWorkspace's sharedWorkspace()'s setIcon:img forFile:targetPath options:0
	if ok is false then error "Could not set icon on " & targetPath
end run
