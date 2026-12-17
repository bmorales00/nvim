-- Init file for neovim
-- This file is responsible for setting up the configuration
-- This is based on the lazy.nvim plugin manager
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
---@diagnostic disable-next-line: undefined-field (fs_stat)
if not (vim.uv or vim.loop).fs_stat(lazypath) then
	local lazyrepo = "https://github.com/folke/lazy.nvim.git"
	local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
	if vim.v.shell_error ~= 0 then
		vim.api.nvim_echo({
			{ "Failed to clone lazy.nvim:\n", "ErrorMsg" },
			{ out, "WarningMsg" },
			{ "\nPress any key to exit..." },
		}, true, {})
		vim.fn.getchar()
		os.exit(1)
	end
end
vim.opt.rtp:prepend(lazypath)

require("config.statusline").setup()
require("config.globals")
require("config.options")
require("config.keymaps")
require("config.autocmds")
require("config.ui2")
require("config.mddog")
require("config.runner")

local plugins = "plugins"

require("lazy").setup({
	spec = { { import = plugins } },
	performance = {
		rtp = {
			disabled_plugins = {
				"gzip",
				"matchit",
				"matchparen",
				"netrw",
				"netrwPlugin",
				"tarPlugin",
				"tohtml",
				"tutor",
				"zip",
				"dir", -- built-in directory browser (0.13); Oil handles directories
			},
		},
	},
	install = { colorscheme = { "lackluster" } },
	checker = { enabled = false },
	ui = { border = "rounded" },
})

vim.opt.runtimepath:prepend(vim.fn.stdpath("config") .. "/treesitter")
