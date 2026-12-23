-- Servers come from home/neovim.nix or a project dev shell; Mason is off.

return {
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      opts.inlay_hints = { enabled = false }
      opts.servers = vim.tbl_deep_extend("force", opts.servers or {}, {
        nil_ls = { enabled = false }, -- lang.nix's pick; home/neovim.nix ships nixd
        nixd = {},
        bashls = {},
        markdown_oxide = {},
      })
    end,
  },
}
