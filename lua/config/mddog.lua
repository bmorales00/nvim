local function run(cmd)
	local result = vim.system(cmd, { text = true }):wait()
	if result.code ~= 0 then
		error(result.stderr ~= "" and result.stderr or (cmd[1] .. " failed"), 0)
	end
	return result.stdout
end

local function applescript_string(s)
	return '"' .. s:gsub("\\", "\\\\"):gsub('"', '\\"') .. '"'
end

local function open_split(file)
	local env = vim.env
	local mac = vim.fn.has("mac") == 1
	local mdd = "mdd " .. vim.fn.shellescape(file)
	if env.TMUX then
		run({ "tmux", "split-window", "-h", "-d", "mdd", file })
	elseif env.HERDR_PANE_ID then
		local out = run({ "herdr", "pane", "split", "--current", "--direction", "right", "--no-focus" })
		run({ "herdr", "pane", "run", vim.json.decode(out).result.pane.pane_id, mdd })
	elseif env.REX_BLOCK then
		run({ "rex", "split", "-b", env.REX_BLOCK, "--split=right", "--focus=false", "--", "mdd", file })
	elseif env.KITTY_WINDOW_ID then
		run({ "kitten", "@", "launch", "--location=vsplit", "--keep-focus", "mdd", file })
	elseif env.WEZTERM_PANE then
		run({ "wezterm", "cli", "split-pane", "--right", "--", "mdd", file })
		run({ "wezterm", "cli", "activate-pane", "--pane-id", env.WEZTERM_PANE })
	elseif mac and env.TERM_PROGRAM == "ghostty" then
		run({
			"osascript",
			"-e",
			([[
tell application "Ghostty"
  set t to focused terminal of selected tab of front window
  set c to new surface configuration
  set command of c to %s
  split t direction right with configuration c
  focus t
end tell]]):format(applescript_string(mdd)),
		})
	elseif mac and env.TERM_PROGRAM == "iTerm.app" then
		run({
			"osascript",
			"-e",
			([[
tell application "iTerm2"
  set s to current session of current window
  tell s to split vertically with default profile command %s
  tell s to select
end tell]]):format(applescript_string(mdd)),
		})
	else
		error("run Neovim inside tmux, Herdr, Rex, kitty, WezTerm, Ghostty or iTerm2", 0)
	end
end

vim.api.nvim_create_user_command("Mddog", function()
	local file = vim.api.nvim_buf_get_name(0)
	if file == "" then
		return vim.notify("Mddog: save the buffer to a file first", vim.log.levels.WARN)
	end
	vim.cmd("silent! update")
	local ok, err = pcall(open_split, file)
	if not ok then
		vim.notify("Mddog: " .. err, vim.log.levels.ERROR)
	end
end, {})

vim.keymap.set("n", "<leader>md", "<cmd>Mddog<cr>", { desc = "Preview in mddog" })
