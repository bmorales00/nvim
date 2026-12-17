-- Run the current file in a terminal split below, based on its extension (<leader>rh or :Run).

--------------------------------------------------------------------------------
-- Languages
--------------------------------------------------------------------------------
-- Each language is a list of options. The runner picks the option whose marker
-- (a file or folder) is closest to the file, searching upward; on a tie the
-- earlier option wins. An option without a marker is the default, used only
-- when no marker is found. There is no fallback: if the picked option's tool is
-- missing, you get an error naming it.
--
-- Placeholders (shell-escaped for you):
--   $file  full path of the file        $dir   folder containing the file
--   $name  file name without extension  $root  folder where the marker was found
--   $out   temp path for compiled programs
--
-- Optional fields:
--   marker = "x" or { "x", "y" }  file/folder that selects this option
--   needs  = { "tool" }           extra tools to check (the command's first word always is)
--   cwd    = "$root"              where to run (default: $dir)
--
-- If the project has a mise config, commands run through `mise exec` automatically.
--
-- Add a language: add an entry. Remove one: delete it.
-- A string makes an extension reuse another entry: `h = "c"`.
local langs = {
	py = {
		{ marker = "uv.lock", cmd = "uv run python $file" },
		{ marker = ".venv", cmd = "$root/.venv/bin/python $file" },
		{ marker = "venv", cmd = "$root/venv/bin/python $file" },
		{ marker = "poetry.lock", cmd = "poetry run python $file" },
		{ cmd = "python3 $file" },
	},

	js = {
		{ marker = { "bun.lock", "bun.lockb" }, cmd = "bun $file" },
		{ cmd = "node $file" },
	},
	mjs = "js",
	cjs = "js",

	ts = {
		{ marker = { "bun.lock", "bun.lockb" }, cmd = "bun $file" },
		{ marker = { "deno.json", "deno.jsonc" }, cmd = "deno run $file" },
		{ cmd = "node --experimental-strip-types $file" },
	},
	mts = "ts",

	go = {
		{ marker = "go.mod", cmd = "go run ." },
		{ cmd = "go run $file" },
	},

	c = { { cmd = "gcc $file -o $out && $out" } },
	cpp = { { cmd = "g++ $file -o $out && $out" } },
	cc = "cpp",
	cxx = "cpp",

	rs = {
		{ marker = "Cargo.toml", cmd = "cargo run" },
		{ cmd = "rustc $file -o $out && $out" },
	},

	lua = { { cmd = "lua $file" } },

	sh = { { cmd = "sh $file" } },
	bash = { { cmd = "bash $file" } },
	zsh = { { cmd = "zsh $file" } },
}

--------------------------------------------------------------------------------
-- Engine
--------------------------------------------------------------------------------
local M = {}

local MISE_MARKERS = { "mise.toml", ".mise.toml", "mise.local.toml", ".mise.local.toml", ".tool-versions" }
local OUT_DIR = vim.fn.stdpath("cache") .. "/runner"

-- One runner split, reused across runs while it stays open
local state = {
	win = nil, ---@type integer?
	job = nil, ---@type integer?
	last = nil, ---@type { cmd: string, cwd: string, label: string }?
}

local function as_list(v)
	return type(v) == "table" and v or { v }
end

local function short(path)
	return vim.fn.fnamemodify(path, ":~")
end

--- Report a failed run as a small traceback in one message
---@param title string
---@param lines? string[]
local function fail(title, lines)
	local msg = { "Run: " .. title }
	for _, line in ipairs(lines or {}) do
		table.insert(msg, "  " .. line)
	end
	vim.notify(table.concat(msg, "\n"), vim.log.levels.ERROR)
end

--- Follow string aliases (`cc = "cpp"`) to the real entry
---@param ext string
---@return table?
local function lookup(ext)
	local entry, seen = langs[ext], {}
	while type(entry) == "string" and not seen[entry] do
		seen[entry] = true
		entry = langs[entry]
	end
	return type(entry) == "table" and entry or nil
end

--- Pick the option whose marker is closest to the file (ties: earlier option wins).
--- An option without a marker is the default when no marker is found.
---@return table? option, string root, string? marker_path
local function pick(entry, file)
	local dir = vim.fs.dirname(file)
	local best, best_root, default
	for _, opt in ipairs(entry) do
		if opt.marker then
			-- Nested list = equal priority, so vim.fs.root returns the closest match
			local root = vim.fs.root(file, { as_list(opt.marker) })
			if root and (not best_root or #root > #best_root) then
				best, best_root = opt, root
			end
		elseif not default then
			default = opt
		end
	end

	if not best then
		return default, dir, nil
	end
	for _, name in ipairs(as_list(best.marker)) do
		local path = vim.fs.joinpath(best_root, name)
		if vim.uv.fs_stat(path) then
			return best, best_root, path
		end
	end
	return best, best_root, best_root
end

--- Replace known $placeholders; anything else (e.g. $HOME) is left to the shell
---@param template string
---@param vars table<string, string>
---@param escape boolean
local function expand(template, vars, escape)
	return (template:gsub("%$(%a+)", function(key)
		local value = vars[key]
		if value == nil then
			return nil
		end
		return escape and vim.fn.shellescape(value) or value
	end))
end

--- Check a tool the way the run will see it (inside the project's mise env, if any)
---@return boolean ok, string? reason
local function has_tool(tool, cwd, use_mise)
	if tool:find("/") then
		return vim.fn.executable(tool) == 1, "not found or not executable"
	end
	if use_mise then
		local result = vim.system(
			{ "mise", "exec", "--", "sh", "-c", 'command -v "$1"', "_", tool },
			{ cwd = cwd, text = true }
		):wait()
		if result.code == 0 then
			return true
		end
		local err = vim.trim(result.stderr or "")
		return false, "not found in the project's mise env" .. (err ~= "" and (" (" .. err .. ")") or "")
	end
	return vim.fn.executable(tool) == 1, "not found on PATH"
end

---@param buf integer
local function close_runner(buf)
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		pcall(vim.api.nvim_win_close, state.win, true)
	elseif vim.api.nvim_buf_is_valid(buf) then
		pcall(vim.api.nvim_buf_delete, buf, { force = true })
	end
end

local function set_winbar(win, icon, hl, label)
	if vim.api.nvim_win_is_valid(win) then
		vim.wo[win].winbar = ("%%#%s# %s %%*%s"):format(hl, icon, (label:gsub("%%", "%%%%")))
	end
end

--- Start `cmd` in the runner split, reusing it if it is still open
---@param cmd string
---@param cwd string
---@param label string
local function launch(cmd, cwd, label)
	if state.job then
		pcall(vim.fn.jobstop, state.job)
	end
	state.last = { cmd = cmd, cwd = cwd, label = label }

	local buf = vim.api.nvim_create_buf(false, true)
	vim.bo[buf].bufhidden = "wipe" -- replacing/closing the split also wipes the old run

	local win = state.win
	if win and vim.api.nvim_win_is_valid(win) then
		vim.api.nvim_win_set_buf(win, buf)
	else
		win = vim.api.nvim_open_win(buf, false, {
			split = "below",
			win = -1, -- full-width split at the bottom of the editor
			height = math.max(8, math.floor(vim.o.lines * 0.3)),
		})
		state.win = win
		vim.wo[win].winfixheight = true
	end

	local job
	vim.api.nvim_win_call(win, function()
		job = vim.fn.jobstart(cmd, {
			term = true,
			cwd = cwd,
			on_exit = function(_, code)
				vim.schedule(function()
					if state.job == job then
						state.job = nil
					end
					if not vim.api.nvim_buf_is_valid(buf) then
						return
					end
					local ok = code == 0
					set_winbar(win, ok and "✓" or ("✗ " .. code), ok and "DiagnosticOk" or "DiagnosticError", label)
					-- Program is done: `q` closes the split even from terminal mode
					vim.keymap.set("t", "q", function()
						close_runner(buf)
					end, { buffer = buf, desc = "Close runner" })
				end)
			end,
		})
	end)

	if job <= 0 then
		close_runner(buf)
		return fail("could not start: " .. cmd)
	end
	state.job = job
	set_winbar(win, "▶", "DiagnosticInfo", label)
	vim.keymap.set("n", "q", function()
		close_runner(buf)
	end, { buffer = buf, desc = "Close runner" })
end

--- Run a command template for `file`, checking its tools first
---@param opt { cmd: string, needs?: string[], cwd?: string }
---@param file string
---@param root string
---@param found string marker description for error messages
local function run_option(opt, file, root, found)
	local vars = {
		file = file,
		dir = vim.fs.dirname(file),
		name = vim.fn.fnamemodify(file, ":t:r"),
		root = root,
		out = vim.fs.joinpath(OUT_DIR, vim.fs.slug(file)),
	}
	local cwd = expand(opt.cwd or "$dir", vars, false)
	local use_mise = vim.fs.root(cwd, { MISE_MARKERS }) ~= nil

	-- The command's first word is always a requirement; `needs` adds more
	local tools = { expand(vim.split(vim.trim(opt.cmd), "%s+")[1], vars, false) }
	vim.list_extend(tools, opt.needs or {})
	if use_mise then
		table.insert(tools, 1, "mise")
	end

	for _, tool in ipairs(tools) do
		local ok, reason = has_tool(tool, cwd, use_mise and tool ~= "mise")
		if not ok then
			return fail("can't run " .. vim.fs.basename(file), {
				"found  " .. found,
				"needs  " .. tool .. "  → " .. reason,
			})
		end
	end

	vim.fs.mkdir(OUT_DIR, { parents = true })
	local cmd = expand(opt.cmd, vars, true)
	if use_mise then
		cmd = "mise exec -- " .. cmd
	end
	launch(cmd, cwd, cmd) -- the split's header shows exactly what ran
end

local function current_file()
	local buf = vim.api.nvim_get_current_buf()
	local file = vim.api.nvim_buf_get_name(buf)
	if vim.bo[buf].buftype ~= "" or file == "" then
		return nil
	end
	vim.cmd("silent! update")
	return file
end

--- Run the current file with the matching entry in the table at the top of this file
function M.run()
	-- From inside the runner split, run the last command again
	if state.win == vim.api.nvim_get_current_win() and state.last then
		return launch(state.last.cmd, state.last.cwd, state.last.label)
	end

	local file = current_file()
	if not file then
		return fail("current buffer is not a saved file")
	end

	local ext = vim.fn.fnamemodify(file, ":e")
	local entry = ext ~= "" and lookup(ext)
	if not entry then
		return fail(("no runner for %s"):format(ext ~= "" and ("." .. ext .. " files") or vim.fs.basename(file)), {
			"add one to the table at the top of lua/config/runner.lua, or use :Run <command>",
		})
	end

	local opt, root, marker = pick(entry, file)
	if not opt then
		return fail("no option matched " .. vim.fs.basename(file), {
			"every ." .. ext .. " option needs a marker and none was found",
		})
	end
	local found = marker and (vim.fs.basename(marker) .. "  (" .. short(root) .. ")") or "no project marker (default)"
	run_option(opt, file, root, found)
end

--- Run a one-off command for the current file. Nothing is saved.
---@param cmd string
function M.run_once(cmd)
	local file = current_file() or vim.fs.joinpath(vim.fn.getcwd(), "[no file]")
	run_option({ cmd = cmd }, file, vim.fs.dirname(file), "one-off command")
end

-- :Run runs the current file; :Run <cmd> runs a one-off command (nothing is saved)
vim.api.nvim_create_user_command("Run", function(args)
	if args.args == "" then
		M.run()
	else
		M.run_once(args.args)
	end
end, {
	nargs = "*",
	complete = "shellcmd",
	desc = "Run current file, or a one-off command (:Run <cmd>)",
})

vim.keymap.set("n", "<leader>rh", M.run, { desc = "Run file" })

return M
