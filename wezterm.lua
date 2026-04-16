local wezterm = require("wezterm")

local config = wezterm.config_builder()

config.color_scheme = "Tokyo Night Moon"
config.window_decorations = "INTEGRATED_BUTTONS|RESIZE"
config.default_cursor_style = "SteadyBlock"
config.max_fps = 90

config.leader = { key = "a", mods = "CTRL", timeout_milliseconds = 2000 }

config.keys = {
	{
		key = "-",
		mods = "LEADER",
		action = wezterm.action.SplitVertical({ domain = "CurrentPaneDomain" }),
	},
	{
		key = "|",
		mods = "LEADER|SHIFT",
		action = wezterm.action.SplitHorizontal({ domain = "CurrentPaneDomain" }),
	},
	{
		key = "x",
		mods = "LEADER",
		action = wezterm.action.CloseCurrentPane({ confirm = true }),
	},
	{ key = "h", mods = "LEADER", action = wezterm.action.ActivatePaneDirection("Left") },
	{ key = "l", mods = "LEADER", action = wezterm.action.ActivatePaneDirection("Right") },
	{ key = "k", mods = "LEADER", action = wezterm.action.ActivatePaneDirection("Up") },
	{ key = "j", mods = "LEADER", action = wezterm.action.ActivatePaneDirection("Down") },

	{
		key = "c",
		mods = "LEADER",
		action = wezterm.action.SpawnTab("CurrentPaneDomain"),
	},
}

for i = 1, 9 do
	table.insert(config.keys, {
		key = tostring(i),
		mods = "LEADER",
		action = wezterm.action.ActivateTab(i - 1),
	})
end

wezterm.on("format-tab-title", function(tab, _tabs, _panes, _config, _hover, _max_width)
	local process_name = tab.active_pane.foreground_process_name or ""
	local pane_title = tab.active_pane.title

	local formatted_title = ""
	local icon = ""

	if process_name:find("nvim") then
		icon = wezterm.nerdfonts.linux_neovim
		formatted_title = pane_title
	elseif process_name:find("lazygit") then
		icon = wezterm.nerdfonts.dev_git_branch
		formatted_title = "Lazygit"
	elseif process_name:find("powershell") or process_name:find("cmd") then
		icon = wezterm.nerdfonts.cod_terminal
		formatted_title = "Shell"
	else
		icon = wezterm.nerdfonts.dev_terminal
		formatted_title = pane_title
	end

	return " " .. tab.tab_index + 1 .. ": " .. icon .. "  " .. formatted_title .. " "
end)

config.window_background_image_hsb = {
	brightness = 0.3,
	-- hue = 1.0,
	-- saturation = 1.0,
}
config.font_size = 11.5
config.window_padding = {
	left = 10,
	right = 10,
	top = 8,
	bottom = 8,
}
config.initial_rows = 30
config.initial_cols = 100
config.inactive_pane_hsb = {
	saturation = 0.8,
	brightness = 0.6,
}

config.scrollback_lines = 5000
config.adjust_window_size_when_changing_font_size = false
config.audible_bell = "Disabled"

return config
