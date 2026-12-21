local ok, nvim_tree = pcall(require, "nvim-tree")
if not ok then return end

nvim_tree.setup({
  -- Keep netrw so "-" still opens it
  disable_netrw      = false,
  hijack_netrw       = false,
  hijack_cursor      = true,
  sync_root_with_cwd = true,

  update_focused_file = { enable = true },

  view = {
    width      = 32,
    side       = "left",
    signcolumn = "no",
  },

  renderer = {
    root_folder_label      = ":~:s?$?/?",
    highlight_git          = "name",
    highlight_opened_files = "name",
    indent_width           = 2,

    indent_markers = {
      enable = true,
      icons  = {
        corner = "└",
        edge   = "│",
        item   = "│",
        bottom = "─",
        none   = " ",
      },
    },

    icons = {
      git_placement = "after",
      glyphs = {
        git = {
          unstaged  = "●",
          staged    = "✓",
          unmerged  = "!",
          renamed   = "➜",
          untracked = "+",
          deleted   = "−",
          ignored   = "◌",
        },
      },
    },
  },

  diagnostics = {
    enable       = true,
    show_on_dirs = true,
  },

  filters = {
    custom = { "^.git$" },
  },
})
