local wezterm = require("wezterm")

local config = wezterm.config_builder()

-- config.font = wezterm.font('3270 Nerd Font Mono')
config.font = wezterm.font_with_fallback({
	"JetBrains Mono",
	"SimSun-ExtB",
})
config.font_size = 11.5
config.font_dirs = { "fonts" }
config.window_frame = {
	font = wezterm.font_with_fallback({
		{ family = "Roboto", weight = "Bold" },
		{ family = "Codex Tab Icon", scale = 0.9 },
		"Devicons",
	}),
}
config.color_scheme = "Tokyo Night Moon"
config.window_decorations = "INTEGRATED_BUTTONS|RESIZE"
config.default_cursor_style = "SteadyBlock"
config.max_fps = 90

config.leader = { key = ";", mods = "CTRL", timeout_milliseconds = 1000 }

config.keys = {
	{
		key = "r",
		mods = "LEADER",
		action = wezterm.action.PromptInputLine({
			description = "Rename tab (leave blank for automatic naming)",
			action = wezterm.action_callback(function(window, _, line)
				if line then
					window:active_tab():set_title(line:match("^%s*(.-)%s*$"))
				end
			end),
		}),
	},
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
	{ key = "n", mods = "LEADER", action = wezterm.action.ActivateTabRelative(1) },
	{ key = "p", mods = "LEADER", action = wezterm.action.ActivateTabRelative(-1) },
	{ key = "{", mods = "SHIFT|ALT", action = wezterm.action.MoveTabRelative(-1) },
	{ key = "}", mods = "SHIFT|ALT", action = wezterm.action.MoveTabRelative(1) },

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


local program_icons = {
	["codex.exe"] = utf8.char(0xf7d2),
	["fg-devtool.exe"] = wezterm.nerdfonts.cod_tools,
	["lazygit.exe"] = wezterm.nerdfonts.dev_git,
	["opencode.exe"] = wezterm.nerdfonts.cod_code,
}

-- В Windows WezTerm может принять вспомогательный процесс за активную программу. Учитываем, кто его запустил
local function index_process(process, root, roots_by_pid, program)
	roots_by_pid[process.pid] = root
	if not program and program_icons[process.name:lower()] then
		program = process
	end
	if process.start_time >= root.latest then
		root.latest = process.start_time
		root.program = program
	end
	for _, child in pairs(process.children) do
		if child.console ~= 0 then
			index_process(child, root, roots_by_pid, program)
		end
	end
end

local function pane_root(pane, roots_by_pid, cached_pid)
	local root = roots_by_pid[cached_pid]
	if root then
		return root
	end
	local foreground = pane:get_foreground_process_info()
	if foreground then
		return roots_by_pid[foreground.pid] or roots_by_pid[foreground.ppid]
	end
end

-- В стандартном заголовке Codex перед именем чата бывает индикатор активности, а после него идёт проект
local function codex_session_name(title)
	title = title:gsub("^● ", ""):gsub("^%[ [!.] %] Action Required | ", "")
	local first, rest = title:match("^(%S+) (.+)$")
	if first and ("⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"):find(first, 1, true) then
		title = rest
	end
	return title:match("^(.+) | [^|]+$")
end

local function automatic_label(tab, program)
	if program.name:lower() == "codex.exe" then
		return codex_session_name(tab:active_pane():get_title())
	end
	return (program.cwd or ""):match("([^/\\]+)[/\\]*$")
end

local function update_title(tab, program, saved)
	local current = tab:get_title()
	local custom = current
	if saved and saved.title == current then
		custom = saved.custom
	end
	if not program then
		if current ~= custom then
			tab:set_title(custom)
		end
		return
	end

	local label = custom ~= "" and custom or automatic_label(tab, program)
	local title = program_icons[program.name:lower()]
	if label then
		title = title .. " " .. label
	end
	if title ~= current then
		tab:set_title(title)
	end
	return { title = title, custom = custom }
end

local pane_roots = {}
local last_scan = 0

wezterm.on("update-status", function(window)
	-- В WezTerm 20240203 обновление статуса запускает таймер следующей проверки
	window:set_right_status("")
	local now = os.time()
	if now == last_scan then
		return
	end
	last_scan = now

	local terminal = wezterm.procinfo.get_info_for_pid(wezterm.procinfo.pid())
	if not terminal then
		return
	end
	local roots_by_pid = {}
	for _, process in pairs(terminal.children) do
		index_process(process, { pid = process.pid, latest = 0 }, roots_by_pid)
	end

	-- При перезагрузке конфигурации отличаем введённое имя от заголовка с иконкой
	local previous = wezterm.GLOBAL.program_titles or {}
	local titles = {}
	local roots = {}
	for _, mux_window in ipairs(wezterm.mux.all_windows()) do
		for _, tab in ipairs(mux_window:tabs()) do
			local pane = tab:active_pane()
			local id = pane:pane_id()
			local root = pane_root(pane, roots_by_pid, pane_roots[id])
			local key = tostring(tab:tab_id())
			if root then
				roots[id] = root.pid
				titles[key] = update_title(tab, root.program, previous[key])
			else
				titles[key] = previous[key]
			end
		end
	end
	pane_roots = roots
	wezterm.GLOBAL.program_titles = titles
end)

config.window_background_image_hsb = {
	brightness = 0.3,
	-- hue = 1.0,
	-- saturation = 1.0,
}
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
