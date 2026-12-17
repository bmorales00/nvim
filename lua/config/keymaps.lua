-- This file is responsible for setting up the keymaps

local mapkey = require("util.keymapper").mapvimkey

-- Buffer Navigation
mapkey("<leader>bn", "bnext", "n", { desc = "Next buffer" })
mapkey("<leader>bp", "bprevious", "n", { desc = "Previous buffer" })
mapkey("<leader>bd", "bdelete", "n", { desc = "Delete buffer" })
mapkey("<leader>bb", "e #", "n", { desc = "Alternate buffer" })
-- mapkey("<leader>`", "e #", "n") -- Switch to Other Buffer

-- Pane and Window Navigation
mapkey("<C-S-h>", "wincmd h", "n", { desc = "Navigate left" })
mapkey("<C-S-j>", "wincmd j", "n", { desc = "Navigate down" })
mapkey("<C-S-k>", "wincmd k", "n", { desc = "Navigate up" })
mapkey("<C-S-l>", "wincmd l", "n", { desc = "Navigate right" })

-- Same keys from inside a terminal
mapkey("<C-S-h>", "wincmd h", "t", { desc = "Navigate left" })
mapkey("<C-S-j>", "wincmd j", "t", { desc = "Navigate down" })
mapkey("<C-S-k>", "wincmd k", "t", { desc = "Navigate up" })
mapkey("<C-S-l>", "wincmd l", "t", { desc = "Navigate right" })
-- mapkey("<C-h>", "wincmd h", "n", { desc = "Navigate left" })
-- mapkey("<C-j>", "wincmd j", "t", { desc = "Navigate down" })
-- mapkey("<C-k>", "wincmd k", "t", { desc = "Navigate up" })
-- mapkey("<C-l>", "wincmd l", "t", { desc = "Navigate right" })

-- Window Management
mapkey("<leader>sv", "vsplit", "n", { desc = "Vertical split" })
mapkey("<leader>sh", "split", "n", { desc = "Horizontal split" })
mapkey("<leader>ss", "wincmd x", "n", { desc = "Swap split" })
mapkey("<C-Up>", "resize +2", "n", { desc = "Increase window height" })
mapkey("<C-Down>", "resize -2", "n", { desc = "Decrease window height" })
mapkey("<C-Left>", "vertical resize +2", "n", { desc = "Increase window width" })
mapkey("<C-Right>", "vertical resize -2", "n", { desc = "Decrease window width" })

-- Show Full File-Path
mapkey("<leader>pa", "file", "n", { desc = "Show file path" })

-- Indenting
vim.keymap.set("v", "<", "<gv", { silent = true, noremap = true, desc = "Indent left" })
vim.keymap.set("v", ">", ">gv", { silent = true, noremap = true, desc = "Indent right" })

local api = vim.api

-- Escaping vim modes
vim.api.nvim_set_keymap("i", "jk", "<ESC>", { noremap = false, desc = "Exit insert mode" })
vim.api.nvim_set_keymap("v", "jk", "<ESC>", { noremap = false, desc = "Exit visual mode" })

-- Cmdline: keep <Up>/<Down> for history even while the completion popup is open
vim.keymap.set("c", "<Up>", function()
	return vim.fn.wildmenumode() == 1 and "<C-e><Up>" or "<Up>"
end, { expr = true, desc = "History back (close completion)" })
vim.keymap.set("c", "<Down>", function()
	return vim.fn.wildmenumode() == 1 and "<C-e><Down>" or "<Down>"
end, { expr = true, desc = "History forward (close completion)" })

-- Comments

if vim.env.TMUX ~= nil then
	api.nvim_set_keymap("n", "<C-_>", "gcc", { noremap = false, desc = "Toggle comment line" })
	api.nvim_set_keymap("v", "<C-_>", "gc", { noremap = false, desc = "Toggle comment selection" })
else
	api.nvim_set_keymap("n", "<C-/>", "gcc", { noremap = false, desc = "Toggle comment line" })
	api.nvim_set_keymap("v", "<C-/>", "gc", { noremap = false, desc = "Toggle comment selection" })
end

-- Rex Pane Focus Handoff using keybind ctrl + h,j,k,l
if vim.env.REX_BLOCK then
	local directions = { h = "left", j = "down", k = "up", l = "right" }

	for key, direction in pairs(directions) do
		vim.keymap.set("n", "<C-S-" .. key .. ">", function()
			local before = vim.api.nvim_get_current_win()
			vim.cmd.wincmd(key)

			if vim.api.nvim_get_current_win() == before then
				vim.system({ "rex", "--autostart=false", "focus", direction })
			end
		end, { desc = "Focus Pane" .. direction })
	end
end
