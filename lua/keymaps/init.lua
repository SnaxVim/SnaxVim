local map = vim.keymap.set

-- clipboard
map({ "n", "x" }, "+", '"+', { desc = "Use Clipboard Register" })
map({ "i", "c" }, "<A-p>", '<C-r>"', { desc = "Paste from Buffer" })

-- edit/selection
map("n", "<leader>>", "v>", { desc = "Indent the Line" })
map("x", "<leader>>", ">gv", { desc = "Indent the Block" })
map("n", "<leader><", "v<", { desc = "Dedent the Line" })
map("x", "<leader><", "<gv", { desc = "Dedent the Block" })
map("n", "<A-j>", "<cmd>move .+1<CR>", { desc = "Move Up the Line" })
map("x", "<A-j>", ":move '>+1<CR>gv", { silent = true, desc = "Move Up the Block" })
map("n", "<A-k>", "<cmd>move .-2<CR>", { desc = "Move Down the Line" })
map("x", "<A-k>", ":move '<-2<CR>gv", { silent = true, desc = "Move Down the Block" })
map("n", "<A-e>", ":e %:h/", { desc = "Edit Relative File" })
map("x", "<C-h>", function()
  local api = vim.api
  local fn = vim.fn
  local text = vim
    .iter(fn.getregion(fn.getpos("v"), fn.getpos("."), { type = api.nvim_get_mode().mode }))
    :map(function(l)
      return (l:gsub("[/\\]", "\\%0"))
    end)
    :join("\\n")
  api.nvim_feedkeys(vim.keycode("<Esc>") .. ":%s/\\V" .. text .. "/", "n", false)
end, { desc = "Replace Selection" })
map({ "n", "x" }, "<A-a>", function()
  local fn = vim.fn
  local view = fn.winsaveview()
  vim.cmd.normal({ vim.keycode("<Esc>ggVG"), bang = true })
  vim.api.nvim_create_autocmd("ModeChanged", {
    once = true,
    pattern = "*:[^vV\x16sS\x13]*",
    callback = function()
      fn.winrestview(view)
    end,
  })
end, { desc = "Select All" })

-- window
map("n", "<C-h>", "<C-w>h", { desc = "Window Switch Left" })
map("n", "<C-l>", "<C-w>l", { desc = "Window Switch Right" })
map("n", "<C-j>", "<C-w>j", { desc = "Window Switch Down" })
map("n", "<C-k>", "<C-w>k", { desc = "Window Switch Up" })
map("n", "<A-Up>", "<C-w>+", { desc = "Window Increase Height" })
map("n", "<A-Down>", "<C-w>-", { desc = "Window Decrease Height" })
map("n", "<A-Right>", "<C-w>>", { desc = "Window Increase Width" })
map("n", "<A-Left>", "<C-w><", { desc = "Window Decrease Width" })

-- buffer operation
map("n", "<C-n>", "<cmd>enew<CR>", { desc = "Buffer New" })
map({ "n", "x" }, "<C-s>", function()
  local api = vim.api
  if api.nvim_buf_get_name(0) == "" then
    api.nvim_feedkeys(vim.keycode("<Esc>:w "), "n", false)
  else
    vim.cmd.update()
  end
end, { desc = "Buffer Save" })

-- terminal
map("t", "<Esc>", "<C-\\><C-n><Plug>(TermEsc)", { desc = "Terminal Switch to Normal Mode" })
map("n", "<Plug>(TermEsc)<Esc>", "i<Esc>", { desc = "Terminal Send Esc" })
map("n", "<A-i>", "<cmd>terminal<CR><cmd>startinsert<CR>", { desc = "Terminal Open" })

-- option
map("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Highlight Clear" })
map("n", "<leader>wt", function()
  local wo = vim.wo
  vim.notify("wrap: " .. (wo.wrap and "off" or "on"))
  wo.wrap = not wo.wrap
end, { desc = "Wrap Toggle" })

-- LSP
map("n", "<leader>wa", vim.lsp.buf.add_workspace_folder, { desc = "LSP Add Workspace Folder" })
map("n", "<leader>wr", vim.lsp.buf.remove_workspace_folder, { desc = "LSP Remove Workspace Folder" })
map("n", "<leader>wl", function()
  vim.print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
end, { desc = "LSP Show Workspace Folder List" })
map("n", "<leader>qf", vim.diagnostic.setloclist, { desc = "LSP Open Diagnostic Quickfix list" })
map("n", "<leader>ci", function()
  local inlay_hint = vim.lsp.inlay_hint
  local is_enabled = inlay_hint.is_enabled()
  vim.notify("inlay hint: " .. (is_enabled and "off" or "on"))
  inlay_hint.enable(not is_enabled)
end, { desc = "LSP Toggle Inlay Hint" })

-- plugins
require("keymaps.conform")
require("keymaps.nvim-dap")
require("keymaps.nvim-dap-view")
