local api = vim.api
local iter = vim.iter
local tbl_get = vim.tbl_get
local tbl_keys = vim.tbl_keys

--- Build a lookup table from nvim-lspconfig names to mason package names
---@param all_pkg_specs RegistryPackageSpec[]
---@return table<string, string>
local function build_lspconfig_to_mason_pkg(all_pkg_specs)
  return iter(all_pkg_specs)
    :filter(function(pkg_spec)
      return tbl_get(pkg_spec, "neovim") ~= nil
        and type(pkg_spec.neovim.lspconfig) == "string"
        and type(pkg_spec.name) == "string"
    end)
    :fold({}, function(acc, pkg_spec)
      acc[pkg_spec.neovim.lspconfig] = pkg_spec.name
      return acc
    end)
end

--- Build a lookup table from binary names to mason package names
---@param all_pkg_specs RegistryPackageSpec[]
---@return table<string, string>
local function build_bin_to_mason_pkg(all_pkg_specs)
  return iter(all_pkg_specs)
    :filter(function(pkg_spec)
      return type(pkg_spec.bin) == "table" and type(pkg_spec.name) == "string"
    end)
    :fold({}, function(acc, pkg_spec)
      iter(tbl_keys(pkg_spec.bin)):each(function(bin)
        acc[bin] = pkg_spec.name
      end)
      return acc
    end)
end

---@class PkgLists
---@field lsps string[]
---@field daps string[]
---@field linters string[]
---@field formatters string[]

--- Extract mason package names from current plugin configurations
---@param lspconfig_to_pkg table<string, string>
---@param bin_to_pkg table<string, string>
---@param lsp_enabled string[]
---@param dap_pkgs string[]
---@param linter_cmds string[]
---@param formatter_cmds string[]
---@return PkgLists
local function extract_pkgname_lists(lspconfig_to_pkg, bin_to_pkg, lsp_enabled, dap_pkgs, linter_cmds, formatter_cmds)
  return {
    lsps = iter(lsp_enabled)
      :map(function(lspcfg_name)
        return lspconfig_to_pkg[lspcfg_name]
      end)
      :totable(),
    daps = dap_pkgs,
    linters = iter(linter_cmds)
      :map(function(cmd)
        return bin_to_pkg[cmd]
      end)
      :totable(),
    formatters = iter(formatter_cmds)
      :map(function(bin)
        return bin_to_pkg[bin]
      end)
      :totable(),
  }
end

--- Resolve declared package names into a flattened, deduplicated list of missing packages
---@param pkglists PkgLists
---@param is_missing fun(pkg: string): boolean
---@return string[]
local function resolve_missing_pkgnames(pkglists, is_missing)
  return tbl_keys(
    iter({ pkglists.lsps, pkglists.daps, pkglists.linters, pkglists.formatters })
      :flatten()
      :filter(is_missing)
      :fold({}, function(acc, pkg)
        acc[pkg] = true
        return acc
      end)
  )
end

--- Return a single-line prompt listing missing tools
---@param packages string[]
---@return string
local function missing_tools_prompt(packages)
  local display_limit = 5
  local body = iter(packages):take(display_limit):join(", ")
  local suffix = #packages > display_limit and string.format(", … (+%d more)", #packages - display_limit) or ""

  return "Missing tools: " .. body .. suffix
end

api.nvim_create_autocmd("FileType", {
  group = api.nvim_create_augroup("mason-install-packages", { clear = true }),
  once = true,
  pattern = "mason",
  callback = function()
    local ok_lspconfig, _ = pcall(require, "lspconfig")
    local lsp_enabled = ok_lspconfig and tbl_keys(vim.lsp._enabled_configs or {}) or {}

    local ok_dap, dapcfg = pcall(require, "configs.nvim-dap")
    local dap_pkgs = (ok_dap and type(dapcfg) == "table" and type(dapcfg.adapters) == "table") and dapcfg.adapters or {}

    local ok_lint, lint = pcall(require, "lint")
    local is_lint_tbl = ok_lint and type(lint) == "table"
    local linters_by_ft = (is_lint_tbl and type(lint.linters_by_ft) == "table") and lint.linters_by_ft or nil
    local linters = (is_lint_tbl and type(lint.linters) == "table") and lint.linters or nil
    local linter_cmds = (linters_by_ft and linters)
        and iter(vim.tbl_values(linters_by_ft))
          :flatten()
          :map(function(lnt)
            local cmd = tbl_get(linters, lnt, "cmd")
            return type(cmd) == "function" and cmd() or cmd
          end)
          :totable()
      or {}

    local ok_conform, conform = pcall(require, "conform")
    local is_conform_tbl = ok_conform and type(conform) == "table"
    local list_all_formatters = (is_conform_tbl and type(conform.list_all_formatters) == "function")
        and conform.list_all_formatters
      or nil
    local formatter_cmds = list_all_formatters
        and iter(list_all_formatters() or {})
          :map(function(fmt)
            return type(fmt) == "table" and { tbl_get(fmt, "name"), tbl_get(fmt, "command") } or {}
          end)
          :flatten()
          :totable()
      or {}

    local registry = require("mason-registry")
    local has_package = type(registry.has_package) == "function" and registry.has_package or nil
    local is_installed = type(registry.is_installed) == "function" and registry.is_installed or nil
    local function is_missing(pkg)
      if has_package and is_installed then
        return has_package(pkg) and not is_installed(pkg) and vim.fn.executable(pkg) == 0
      end
      return false
    end

    pcall(registry.refresh, function()
      local ok_all_pkg_specs, all_pkg_specs = pcall(registry.get_all_package_specs)

      if ok_all_pkg_specs then
        local lspconfig_to_pkg = build_lspconfig_to_mason_pkg(all_pkg_specs)
        local bin_to_pkg = build_bin_to_mason_pkg(all_pkg_specs)

        local pkglists =
          extract_pkgname_lists(lspconfig_to_pkg, bin_to_pkg, lsp_enabled, dap_pkgs, linter_cmds, formatter_cmds)
        local pkgs = resolve_missing_pkgnames(pkglists, is_missing)

        if not vim.tbl_isempty(pkgs) then
          vim.ui.select({ true, false }, {
            prompt = missing_tools_prompt(pkgs),
            format_item = function(item)
              return item and "Install" or "Skip"
            end,
          }, function(choice)
            local get_package = registry.get_package
            if choice and type(get_package) == "function" then
              iter(pkgs):map(get_package):each(function(pkg)
                pkg:install()
              end)
            end
          end)
        end
      else
        vim.notify("Failed to load package metadata from mason-registry.", vim.log.levels.WARN)
      end
    end)
  end,
})
