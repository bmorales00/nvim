return {
	"jakewvincent/mkdnflow.nvim",
	ft = { "markdown" },
	opts = {
		modules = {
			conceal = false, -- render-markdown.nvim handles concealing/rendering
			completion = false, -- marksman LSP already provides link completion
		},

		-- Resolve links from the project root (same root marker as marksman);
		-- fall back to the current file's directory outside a git repo
		path_resolution = {
			primary = "root",
			fallback = "current",
			root_marker = ".git",
		},

		links = {
			-- `[My Note]` -> `my-note.md` (default would prefix the date)
			transform_on_create = function(text)
				return text:gsub("[ /]", "-"):lower()
			end,
		},

		-- Keep mkdnflow's to-do highlighting off; render-markdown renders checkboxes
		to_do = { highlight = false },

		-- All leader maps live under <leader>m (+Markdown) to avoid clashing with
		-- <leader>d (diagnostics), <leader>p* (path/diagnostics), <leader>n (+Diagnostics)
		-- and Oil's global `-`
		mappings = {
			-- Headings (`+`/`-` freed so Oil's `-` keeps working in markdown)
			MkdnIncreaseHeading = { { "n", "v" }, "<leader>m+" },
			MkdnDecreaseHeading = { { "n", "v" }, "<leader>m-" },

			-- Lists
			MkdnUpdateNumbering = { "n", "<leader>mn" },

			-- Links
			MkdnCreateLinkFromClipboard = { { "n", "v" }, "<leader>mp" },

			-- Tables
			MkdnTableNewRowBelow = { "n", "<leader>mr" },
			MkdnTableNewRowAbove = { "n", "<leader>mR" },
			MkdnTableNewColAfter = { "n", "<leader>mc" },
			MkdnTableNewColBefore = { "n", "<leader>mC" },
			MkdnTableDeleteRow = { "n", "<leader>mx" },
			MkdnTableDeleteCol = { "n", "<leader>mX" },
			MkdnTableAlignLeft = { "n", "<leader>mal" },
			MkdnTableAlignRight = { "n", "<leader>mar" },
			MkdnTableAlignCenter = { "n", "<leader>mac" },
			MkdnTableAlignDefault = { "n", "<leader>max" },

			-- Folds
			MkdnFoldSection = { "n", "<leader>mf" },
			MkdnUnfoldSection = { "n", "<leader>mF" },
		},
	},
}
