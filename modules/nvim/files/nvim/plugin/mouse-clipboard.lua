-- Mouse selection -> system clipboard, and a clipboard that survives a stale DISPLAY.
--
-- (a) Live display probe. A long-lived terminal server (herdr, tmux, ...) hands its panes the
--     DISPLAY / XAUTHORITY it started with; after a re-login the X server can come back under
--     another display number and the clipboard provider (xsel) finds no display. No number is
--     assumed: the first display that actually answers wins, trying the current one, then the
--     desktop session's (systemd --user environment, refreshed at every login), then every X
--     socket this user owns. On a Wayland session with wl-copy the wl-clipboard provider works
--     without a display, so nothing is done.
--
--     Load order: init.lua -> lazy.nvim, which sources this plugin/ file during startup. Neovim
--     loads its clipboard provider lazily (first has('clipboard') or "+ register use) and caches
--     the verdict in g:loaded_clipboard_provider; if something loaded it before this file ran,
--     the provider is reloaded after the display is fixed (the documented
--     `unlet g:loaded_clipboard_provider | runtime autoload/provider/clipboard.vim`).
--
-- (b) Visual-mode mouse release copies: releasing a mouse drag or a double-click selection
--     yanks it to "+, while nvim keeps the mouse (click moves the cursor, wheel scrolls).

local function x_answers(display, xauth)
  local env = { DISPLAY = display, XAUTHORITY = xauth }
  local ok, res = pcall(function()
    return vim.system({ "xsel", "--clipboard", "--output" }, { env = env, timeout = 1000 }):wait()
  end)
  return ok and res.code == 0
end

local function session_env()
  local ok, res = pcall(function()
    return vim.system({ "systemctl", "--user", "show-environment" }, { timeout = 1000 }):wait()
  end)
  local session = {}
  if ok and res.code == 0 and res.stdout then
    for line in res.stdout:gmatch("[^\n]+") do
      local k, v = line:match("^([%u_]+)=(.*)$")
      if k then
        session[k] = v
      end
    end
  end
  return session
end

-- returns true when DISPLAY / XAUTHORITY were changed
local function fix_display()
  if vim.env.WAYLAND_DISPLAY and vim.fn.executable("wl-copy") == 1 then
    return false -- Wayland: the wl-clipboard provider needs no X display
  end
  if vim.fn.executable("xsel") == 0 then
    return false
  end
  if vim.env.DISPLAY and x_answers(vim.env.DISPLAY, vim.env.XAUTHORITY) then
    return false
  end
  local candidates = {}
  local session = session_env()
  if session.DISPLAY then
    candidates[#candidates + 1] = { session.DISPLAY, session.XAUTHORITY or vim.env.XAUTHORITY }
  end
  local uid = vim.uv.getuid()
  if vim.uv.fs_stat("/tmp/.X11-unix") then
    for name in vim.fs.dir("/tmp/.X11-unix") do
      local n = name:match("^X(%d+)$")
      local st = n and vim.uv.fs_stat("/tmp/.X11-unix/" .. name)
      if st and st.uid == uid then
        candidates[#candidates + 1] = { ":" .. n, vim.env.XAUTHORITY or session.XAUTHORITY }
      end
    end
  end
  for _, c in ipairs(candidates) do
    if c[1] ~= vim.env.DISPLAY or c[2] ~= vim.env.XAUTHORITY then
      if x_answers(c[1], c[2]) then
        vim.env.DISPLAY, vim.env.XAUTHORITY = c[1], c[2]
        return true
      end
    end
  end
  return false
end

if fix_display() and vim.g.loaded_clipboard_provider ~= nil and vim.g.loaded_clipboard_provider ~= 2 then
  vim.g.loaded_clipboard_provider = nil
  vim.cmd("runtime autoload/provider/clipboard.vim")
end

vim.keymap.set("v", "<LeftRelease>", '"+y', { desc = "Copy mouse selection to clipboard" })
vim.keymap.set("v", "<2-LeftRelease>", '"+y', { desc = "Copy double-clicked word to clipboard" })
