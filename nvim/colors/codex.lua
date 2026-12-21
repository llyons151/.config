-- Muted syntax palette matched to the supplied Codex diff screenshot.
vim.cmd("highlight clear")
if vim.fn.exists("syntax_on") == 1 then vim.cmd("syntax reset") end
vim.o.background = "dark"
vim.o.termguicolors = true
vim.g.colors_name = "codex"

local p = {
  bg = "#1E2227", fg = "#D2D5DC", muted = "#88929F",
  blue = "#81A2BE", cyan = "#83BECF", green = "#A8BE80",
  purple = "#B294BB", red = "#CC7777", yellow = "#D6BD82",
  add = "#20392B", delete = "#40282C", change = "#293848",
}
local function hi(group, spec) vim.api.nvim_set_hl(0, group, spec) end
local groups = {
  Normal = { fg = p.fg, bg = "NONE" }, NormalNC = { fg = p.fg, bg = "NONE" },
  NormalFloat = { fg = p.fg, bg = "NONE" },
  FloatBorder = { fg = p.blue, bg = "NONE" },
  Comment = { fg = p.muted, italic = true },
  Constant = { fg = p.purple }, String = { fg = p.green },
  Character = { fg = p.green }, Number = { fg = p.purple }, Boolean = { fg = p.purple },
  Identifier = { fg = p.fg }, Function = { fg = p.cyan },
  Statement = { fg = p.blue }, Keyword = { fg = p.blue }, Operator = { fg = p.blue },
  PreProc = { fg = p.purple }, Type = { fg = p.cyan }, Special = { fg = p.cyan },
  Delimiter = { fg = p.fg }, Todo = { fg = p.yellow, bold = true },
  LineNr = { fg = "#647180" }, CursorLineNr = { fg = p.yellow, bold = true },
  CursorLine = { bg = "#282E36" }, ColorColumn = { bg = "#282E36" },
  SignColumn = { bg = "NONE" }, EndOfBuffer = { fg = "#39424C" },
  NonText = { fg = "#4D5966" }, Whitespace = { fg = "#4D5966" },
  Visual = { bg = "#3A4859" }, Search = { fg = p.bg, bg = p.yellow },
  IncSearch = { fg = p.bg, bg = p.cyan }, MatchParen = { bg = "#405365", bold = true },
  Pmenu = { fg = p.fg, bg = "#292F38" }, PmenuSel = { bg = "#3A4859", bold = true },
  PmenuSbar = { bg = "#303844" }, PmenuThumb = { bg = p.muted },
  StatusLine = { fg = p.fg, bg = "#303844" }, StatusLineNC = { fg = p.muted, bg = "#252B33" },
  WinSeparator = { fg = "#495462" }, Folded = { fg = p.muted, bg = "#282E36" },
  Directory = { fg = p.blue }, Title = { fg = p.cyan, bold = true },
  DiffAdd = { bg = p.add }, DiffDelete = { fg = p.red, bg = p.delete },
  DiffChange = { bg = p.change }, DiffText = { bg = "#3B5266" },
  diffAdded = { fg = p.green }, diffRemoved = { fg = p.red },
  GitSignsAdd = { fg = p.green }, GitSignsChange = { fg = p.blue }, GitSignsDelete = { fg = p.red },
  DiagnosticError = { fg = p.red }, DiagnosticWarn = { fg = p.yellow },
  DiagnosticInfo = { fg = p.blue }, DiagnosticHint = { fg = p.cyan },
  ErrorMsg = { fg = p.red }, WarningMsg = { fg = p.yellow },
  NvimTreeNormal = { fg = p.fg, bg = "NONE" }, NvimTreeNormalNC = { fg = p.fg, bg = "NONE" },
  NvimTreeWinSeparator = { fg = "#495462", bg = "NONE" }, NvimTreeCursorLine = { bg = "#282E36" },
  NvimTreeRootFolder = { fg = p.yellow, bold = true }, NvimTreeFolderName = { fg = p.blue },
  NvimTreeOpenedFolderName = { fg = p.blue, bold = true }, NvimTreeEmptyFolderName = { fg = p.muted },
  NvimTreeFolderIcon = { fg = p.blue }, NvimTreeIndentMarker = { fg = "#39424C" },
  NvimTreeFolderArrowClosed = { fg = p.muted }, NvimTreeFolderArrowOpen = { fg = p.muted },
  NvimTreeOpenedHL = { fg = p.cyan }, NvimTreeSpecialFile = { fg = p.yellow },
  NvimTreeExecFile = { fg = p.green }, NvimTreeImageFile = { fg = p.purple },
  NvimTreeSymlink = { fg = p.cyan },
  NvimTreeGitDirtyIcon = { fg = p.yellow }, NvimTreeGitStagedIcon = { fg = p.green },
  NvimTreeGitNewIcon = { fg = p.green }, NvimTreeGitRenamedIcon = { fg = p.purple },
  NvimTreeGitDeletedIcon = { fg = p.red }, NvimTreeGitMergeIcon = { fg = p.red },
  NvimTreeGitIgnoredIcon = { fg = "#4D5966" },
}
for group, spec in pairs(groups) do hi(group, spec) end
for group, target in pairs({
  ["@variable"] = "Identifier", ["@variable.builtin"] = "Identifier",
  ["@variable.parameter"] = "Identifier", ["@variable.member"] = "Identifier",
  ["@property"] = "Identifier", ["@function"] = "Function",
  ["@function.builtin"] = "Function", ["@function.method"] = "Function",
  ["@constructor"] = "Type", ["@keyword"] = "Keyword",
  ["@operator"] = "Operator", ["@punctuation"] = "Delimiter",
  ["@string"] = "String", ["@number"] = "Number", ["@boolean"] = "Boolean",
  ["@comment"] = "Comment", ["@type"] = "Type", ["@constant"] = "Constant",
  ["@lsp.type.variable"] = "Identifier", ["@lsp.type.parameter"] = "Identifier",
  ["@lsp.type.property"] = "Identifier", ["@lsp.type.function"] = "Function",
  ["@lsp.type.method"] = "Function",
}) do hi(group, { link = target }) end
