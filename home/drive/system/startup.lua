
local _stat = stat


-- load default palette
local p = fetch"/system/palettes/system.pal"
if (p) p:poke(0x5000)
_signal(66) -- the palette used when reset using pal()
store("/ram/shared/default.pal", p) -- default palette used by map / gfx / anyone who wants to

-- load settings
local sdat = fetch"/appdata/system/settings.pod"
if type(sdat) ~= "table" -- doesn't exist or needs to be mended
then
	-- install defaults
	sdat = fetch"/system/misc/default_settings.pod"
	if (stat(317) > 0) then -- cart player
		sdat.wallpaper = "/system/wallpapers/pattern.p64"
		sdat.theme = "/system/themes/classic.theme"
	end
	store("/appdata/system/settings.pod", sdat)
end


-- filenav.pod is deprecated; move snap_to_grid to settings.pod

fdat = fetch"/appdata/system/filenav.pod"
if type(fdat) == "table" then
	_fdelete("/appdata/system/filenav.pod")
	sdat.snap_to_grid = fdat.snap_to_grid
	store("/appdata/system/settings.pod", sdat)
end

-- clear out deprecated settings values
if sdat.shift_magnify or sdat.bejangle_cursor or sdat.stretch_to_window
then
	sdat.shift_magnify = nil
	sdat.bejangle_cursor = nil
	sdat.stretch_to_window = nil
	store("/appdata/system/settings.pod", sdat)
end


-- settings added since first release should default to a non-nil value

if (sdat.anywhen == nil) then
	sdat.anywhen = true
	store("/appdata/system/settings.pod", sdat)
end

if (sdat.pixel_scale == nil) then
	sdat.pixel_scale = 2
	store("/appdata/system/settings.pod", sdat)
end

if (sdat.snap_to_grid == nil) then
	sdat.snap_to_grid = false
	store("/appdata/system/settings.pod", sdat)
end

if (sdat.check_for_cart_updates == nil) then
	sdat.check_for_cart_updates = true
	store("/appdata/system/settings.pod", sdat)
end

-- custom startup could opt to run different window / program manager
create_process("/system/pm/pm.lua")
create_process("/system/wm/wm.lua")


-- load key controls (mappings from controller buttons to key scancodes) or install defaults
-- handled by program manager
local keycons = fetch"/appdata/system/key_controls.pod"
if type(keycons) ~= "table" then
	-- install defaults
	keycons = fetch"/system/misc/default_key_controls.pod"
	store("/appdata/system/key_controls.pod", keycons)
--[[
	store("/appdata/system/key_controls.pod",{[0] =
			80,79,82,81, -- Left Stick: LRUD cursors
			{29,6},      -- [0] Z or C
			{27,5},      -- [X] X or V
			40,0,        -- Pause: Enter, [reserved btn7]
			4,7,26,22,   -- Right Stick ADWS
			9,10,20,8    -- [<3] F  [/] G  [SL] Q  [SR] E
	})
]]
end
send_message(2, {event="load_key_controls"})



if (stat(315) > 0) then
	-- headless script
	create_process(stat(316))
	return
end


------------------------------------------------------------------------------------------------
-- set host window icon
------------------------------------------------------------------------------------------------



if (stat(317) & 0x2) > 0 then
	-- export
	local meta = _fetch_metadata_from_file("/ram/expcart/.info.pod") or {}

	-- matches preference in export.lua
	local icon = meta.export_icon
	if (type(icon) ~= "userdata" or icon:width() ~= 16 or icon:height() ~= 16) icon = meta.icon
	if (type(icon) ~= "userdata" or icon:width() ~= 16 or icon:height() ~= 16) then
		-- default: pink/purple cart icon
		icon = unpod("b64:bHo0AFYAAABUAAAA8AFweHUAQyAQEASAHsAOEA6wBADwBw8XEA6wDQAOwB6wHgAOoB4ALoAeAA4CAPABcA4NAA0ADhAOYA4NEA0OEBEA8AMQDgAOoD6QLgAOoB4NAA6wLmA=")
	end

	-- set icon and title
	_set_host_window_icon(icon)
	if (meta.title and meta.title ~= "") _set_host_window_title(meta.title)

else
	-- window icon shouldn't be too loud; competes with picotron menu button in ubuntu (icon shown top left, right above it)
	-- so maybe default grey icon ramp isn't so bad
	local meta = _fetch_metadata_from_file("/system/.info.pod") or {}
	_set_host_window_icon(meta.icon)
	_set_host_window_title("Picotron") -- redundant; same as default
end


------------------------------------------------------------------------------------------------
--   hold down lctrl + rctrl on boot to start with a minimal terminal setup
--   useful for recovering from borked /appdata/system/startup.lua
------------------------------------------------------------------------------------------------

-- give a guaranteed short window to skip

for i=1,20 do
	flip()
	if (stat(988) > 0) bypass = true _signal(35) 
end


if (bypass) then
	create_process("/system/apps/terminal.lua", 
		{
			window_attribs = {fullscreen = true, pwc_output = true},
		}
	)
	return
end
------------------------------------------------------------------------------------------------
local runtime_version, system_version = stat(5)
local system_meta = _fetch_metadata_from_file("/system/.info.pod") or {}
if (system_meta.version ~= system_version) then
	_printh("** version mismatch // /system: "..system_meta.version.." expects binaries: "..system_version) -- commented; don't have printh yet
	send_message(3, {event="report_error", content = "** system version mismatch **"})
	send_message(3, {event="report_error", content = "/system version is: "..system_meta.version})
	send_message(3, {event="report_error", content = "this build expects: "..system_version})
end
------------------------------------------------------------------------------------------------


-- starting userland programs (with blank untitled files)

-- open editors and create default cart layout
mkdir "/ram/cart/gfx"
mkdir "/ram/cart/map"
mkdir "/ram/cart/sfx"

-- default file name are used by the automatic resource loader
-- (in many cases only these 4 files are needed in a cartridge)


-- aliases

mount("/system/util/dir.lua","/system/util/ls.lua")   
mount("/system/util/edit.lua","/system/util/open.lua") 


-- create & populate default workspaces  
-- 0.2.0e: inside a regular process so that can use bbs:// carts as default editors (startup.lua is not wrapped by create_process())

if (_stat(335) == 1) then
	-- native window export --> launch directly into process 4
	create_process("/ram/expcart/main.lua",{window_attribs={player_cart=true}})
else
	create_process("/system/misc/load_workspaces.lua")
end

--[[
if stat(317) > 0 then 
	-- player startup
	-- mount /system and anything in /cart using fstat

	function fstat_all(path)
		local l = ls(path)
		if (l) then
			for i=1,#l do
				local k = fstat(path.."/"..l[i])
				if (k == "folder") fstat_all(path.."/"..l[i])
			end
		end
	end
	fstat_all("/system")
	fstat_all("/ram/expcart")

	-- no more cartridge mounting (exports are only allowed to load/run the carts they were exported with)
	
	if ((stat(317) & 0x3) == 0x3) then -- player that has embedded rom
		-- printh("** sending signal 39: disabling mounting **")
		_signal(39) 
	end

	create_process("/system/misc/load_player.lua")

	-- (don't need custom startup.lua -- the exported / bbs cart itself can play that role)

else

	-- populate tooltray with widgets
	create_process("/system/misc/load_widgets.lua")

	-- userland startup
	if fstat("/appdata/system/startup.lua") then
		create_process("/appdata/system/startup.lua")
	end

end
]]



