require("core.plugins")
require("core.cmp")
require("core.mappings")
require("core.options")
require("core.colors")
require("core.diagnostics")
require("core.telescope")
require("core.nvimtree")
require("core.lsp")

vim.o.termguicolors = true

-- themer: colors of the active theme (no file = codex, as above)
local themer = vim.fn.expand("~/.config/themer/current/nvim.lua")
if vim.fn.filereadable(themer) == 1 then pcall(dofile, themer) end
