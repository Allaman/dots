-- Migrated from tmux, zellij, Herdr, Ghostty, kitty and Alacritty.

-- tmux: ~/.tmux.conf (prefix ctrl+a)
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })
rex.bind("ctrl+a>x", "pane.close")
rex.bind("ctrl+a>c", "client.tab.new")
rex.bind("ctrl+a>t", "track_then", { action = "session.switch" })
rex.bind("ctrl+a>v", "pane.split", { direction = "right" })
rex.bind("ctrl+a>s", "pane.split", { direction = "down" })

rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+a>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("ctrl+a>shift+h", "pane.resize", { amount = 5, direction = "left" })
rex.bind("repeat/shift+h", "pane.resize", { amount = 5, direction = "left" })
rex.bind("ctrl+a>shift+j", "pane.resize", { amount = 5, direction = "down" })
rex.bind("repeat/shift+j", "pane.resize", { amount = 5, direction = "down" })
rex.bind("ctrl+a>shift+k", "pane.resize", { amount = 5, direction = "up" })
rex.bind("repeat/shift+k", "pane.resize", { amount = 5, direction = "up" })
rex.bind("ctrl+a>shift+l", "pane.resize", { amount = 5, direction = "right" })
rex.bind("repeat/shift+l", "pane.resize", { amount = 5, direction = "right" })

rex.bind("ctrl+a>shift+.", "pane.move", { direction = "down" })
rex.bind("ctrl+a>shift+,", "pane.move", { direction = "up" })
rex.bind("cmd+p", "client.tab.previous")
rex.bind("cmd+n", "client.tab.next")
rex.bind("cmd+enter", "client.quick_terminal.toggle")
rex.bind("ctrl+a>r", "client.config.reload")

-- sesh: pick a session or zoxide directory in a floating pane
rex.action({
  name = "sesh",
  title = "Connect to Session or Project…",
  run = function(ctx, args)
    rex.session.new_layer({
      bounds = { 0.15, 0.15, 0.7, 0.7 },
      focus = true,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        options = { command = { os.getenv("HOME") .. "/.config/rex/bin/rex-sesh" } },
      }),
    })
  end,
})
rex.bind("ctrl+a>f", "sesh")

-- pluck: pick a URL, path, hash or IP from the focused pane
rex.action({
  name = "pluck",
  title = "Pluck from Pane…",
  run = function(ctx, args)
    rex.session.new_layer({
      bounds = { 0.15, 0.15, 0.7, 0.7 },
      focus = true,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        options = { command = { os.getenv("HOME") .. "/.config/rex/bin/rex-pluck", ctx.block_id } },
      }),
    })
  end,
})

-- fingers: hints drawn over the pane itself, like tmux-fingers.
-- The action snapshots the pane, finds matches and renders the hint frame;
-- a bare sh prints it in a hidden pane at the same size, which is then
-- swapped into the pane's place. That sh also reads the hint keys and hands
-- them to fingers_key (a Rex mode would pop up its key list).
--   hint: copy · shift+hint: paste into the pane · esc: cancel
local fingers_alphabet = "asdfjklghqweruiopcvbnmtx" -- qwertz-friendly: no y/z
local fingers_frame = os.getenv("HOME") .. "/.local/state/rex/fingers.frame"
local fingers_ready = fingers_frame .. ".shown"
local rex_cli = (
  os.getenv("REX_BIN_DIR")
  or "/Users/michael/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS"
) .. "/rex"
-- Runs in the hint pane: show the frame, then pass each key on until the
-- action closes the pane. Esc or ctrl-c cancels.
local fingers_keys = [[
cat "$0"; : >"$1"; stty raw -echo
esc=$(printf '\033'); intr=$(printf '\003')
while k=$(dd bs=1 count=1 2>/dev/null); do
  # Rex may send an escape sequence when the pane gets focus; only a lone esc cancels.
  if [ "$k" = "$esc" ]; then
    stty min 0 time 1; seq=$(dd bs=64 count=1 2>/dev/null); stty min 1 time 0
    [ -n "$seq" ] && continue
  fi
  case $k in
    "$esc" | "$intr") exec "$2" do fingers_cancel ;;
    *) "$2" do fingers_key key="$k" ;;
  esac
done
]]
-- Block methods return nothing inside config actions, so a script fetches the snapshot.
local fingers_snapshot = [[
local on = { session_id = %q, block_id = %q }
local size = rex.invoke("com.superlogical.terminal.size", {}, on)
local vt = rex.invoke("com.superlogical.terminal.format", { format = "vt" }, on)
return { rows = size.rows, columns = size.columns, content = vt.content }
]]
local fingers_state

local function find_rect(node, block_id)
  if node.block_id == block_id then
    return node.rect
  end
  if node.split then
    return find_rect(node.split.before, block_id) or find_rect(node.split.after, block_id)
  end
end

-- The window holding a tiled pane and the pane's rect in it.
local function pane_place(session, target)
  for _, w in ipairs(rex.call("session.view", { session_id = session }).windows) do
    for _, layer in ipairs(w.layers) do
      local r = layer.kind == "tiled" and layer.layout and find_rect(layer.layout, target)
      if r then
        return w.window_id, r
      end
    end
  end
end

-- Runs command in a hidden pane of the target's size and swaps it into the
-- target's place once the command has created the ready file, so the swap
-- never shows a blank pane. (A floating layer would be 2 rows shorter.)
local function cover_pane(session, target, window, rect, size, command, ready)
  os.remove(ready)
  local new = rex.call("session.new_layer", {
    session_id = session,
    window_id = window,
    bounds = rect,
    layout = rex.layout.block({
      flavor = "com.superlogical.terminal.shell",
      options = { command = command, shell = "none", size = { columns = size.columns, rows = size.rows } },
    }),
  })
  local block = new.block_ids[1]
  rex.call("session.set_layer_state", { session_id = session, layer_id = new.layer_id, state = "minimized" })
  local deadline = os.clock() + 0.5
  while os.clock() < deadline do
    local shown = io.open(ready)
    if shown then
      shown:close()
      break
    end
  end
  rex.call("session.swap_blocks", { session_id = session, block_id = block, other_block_id = target })
  rex.call("session.set_layer_state", { session_id = session, layer_id = new.layer_id, state = "minimized" })
  rex.call("session.focus_block", { session_id = session, block_id = block })
  return block, new.layer_id
end

local fingers_patterns = {
  "%a[%w+.-]*://[^%s<>\"'`(){}%[%]]+", -- URL
  "[%w._-]+@[%w.-]+:[%w./-]+", -- git@host:repo
  "[~%.]*/[%w._/@+%%-]+", -- absolute, ~ and ./ paths
  "[%w_.%%-]+/[%w_./%%-]*%.%w+", -- relative path with an extension
  "%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x", -- UUID
  "%f[%w][0-9a-f]+%f[%W]", -- git hash
  "%f[%d]%d+%.%d+%.%d+%.%d+", -- IPv4
}

local function plain(line)
  line = line:gsub("\27%[(%d*)C", function(n)
    return string.rep(" ", tonumber(n) or 1)
  end)
  return (
    line
      :gsub("\27%][^\7\27]*\7", "")
      :gsub("\27%][^\27]*\27\\", "")
      :gsub("\27%[[%d;?:]*[ -/]*[@-~]", "")
      :gsub("\27[()]%w", "")
  )
end

local function line_matches(text)
  local spans = {}
  for p, pattern in ipairs(fingers_patterns) do
    local init = 1
    while true do
      local s, e = text:find(pattern, init)
      if not s then
        break
      end
      init = e + 1
      local m = text:sub(s, e)
      local ok = true
      if p == 6 then
        ok = #m >= 7 and #m <= 40 and m:find("%d") ~= nil
      elseif p == 7 then
        for octet in m:gmatch("%d+") do
          ok = ok and #octet <= 3
        end
      end
      if p == 3 or p == 4 or p == 7 then
        for _ = 1, (p == 7 and 1 or 2) do
          local port = text:match("^:%d+", e + 1)
          if port then
            e = e + #port
          end
        end
      end
      while e > s and (".,;:)]'\""):find(text:sub(e, e), 1, true) do
        e = e - 1
      end
      if ok and e > s then
        spans[#spans + 1] = { s = s, e = e }
      end
    end
  end
  table.sort(spans, function(a, b)
    return a.s < b.s or (a.s == b.s and a.e > b.e)
  end)
  local picked, last = {}, 0
  for _, span in ipairs(spans) do
    if span.s > last then
      picked[#picked + 1] = span
      last = span.e
    end
  end
  return picked
end

local function hints_for(n)
  local hints = {}
  local k = #fingers_alphabet
  for i = 1, n do
    if n <= k then
      hints[i] = fingers_alphabet:sub(i, i)
    else
      local a, b = math.floor((i - 1) / k) + 1, (i - 1) % k + 1
      hints[i] = fingers_alphabet:sub(a, a) .. fingers_alphabet:sub(b, b)
    end
  end
  return hints
end

local function fingers_finish(text, paste)
  local st = fingers_state
  fingers_state = nil
  if not st then
    return
  end
  if text then
    rex.exec({ "/usr/bin/pbcopy" }, { stdin = text })
  end
  rex.call("session.swap_blocks", { session_id = st.session, block_id = st.block, other_block_id = st.target })
  rex.call("session.focus_block", { session_id = st.session, block_id = st.target })
  if text and paste then
    rex.exec({ rex_cli, "send", "-s", st.session, "-b", st.target, text })
  end
  -- Last: closing the hint pane ends the `rex do` in it that may be running this.
  rex.call("session.close_layer", { session_id = st.session, layer_id = st.layer })
end

rex.action({
  name = "fingers",
  title = "Hint Matches in Pane…",
  run = function(ctx, args)
    if fingers_state then
      fingers_finish()
    end
    local target, session = ctx.block_id, ctx.session_id
    local window, rect = pane_place(session, target)
    if not rect then
      return
    end

    local snap = rex.exec({ rex_cli, "do", "-s", session, "-e", fingers_snapshot:format(session, target) })
    if not (snap and snap.ok) then
      return
    end
    local size = rex.json.decode(snap.stdout)
    local vt = size.content
    -- Rows are joined by \r\n; drop the newline the formatter may add at the end.
    vt = vt:gsub("([^\r])\n$", "%1")
    local lines = {}
    for line in (vt .. "\r\n"):gmatch("(.-)\r\n") do
      lines[#lines + 1] = line
    end
    local screen = {}
    for i = math.max(1, #lines - size.rows + 1), #lines do
      screen[#screen + 1] = lines[i]
    end
    while #screen < size.rows do
      table.insert(screen, 1, "")
    end

    -- A row that fills the pane's width wrapped onto the next one, so such rows
    -- are matched as one line and a match may cover several rows.
    local function width(text)
      return select(2, text:gsub("[^\128-\191]", ""))
    end
    local lines_of_text, current = {}, nil
    for row, line in ipairs(screen) do
      local text = plain(line)
      if not current then
        current = { row = row, text = "", starts = {} }
        lines_of_text[#lines_of_text + 1] = current
      end
      current.starts[#current.starts + 1] = #current.text + 1
      current.text = current.text .. text
      if width(text) < size.columns then
        current = nil
      end
    end

    -- Matches bottom first, so the nearest get the shortest hints; equal text shares one.
    -- Each match is drawn as pieces, one per row it covers.
    local found, order, seen = {}, {}, {}
    for i = #lines_of_text, 1, -1 do
      local l = lines_of_text[i]
      for _, span in ipairs(line_matches(l.text)) do
        local m = l.text:sub(span.s, span.e)
        local pieces = {}
        for r, start in ipairs(l.starts) do
          local stop = (l.starts[r + 1] or #l.text + 1) - 1
          local from, to = math.max(span.s, start), math.min(span.e, stop)
          if from <= to then
            pieces[#pieces + 1] = {
              row = l.row + r - 1,
              col = width(l.text:sub(start, from - 1)) + 1,
              text = l.text:sub(from, to),
            }
          end
        end
        found[#found + 1] = { text = m, pieces = pieces }
        if not seen[m] then
          seen[m] = true
          order[#order + 1] = m
        end
      end
    end
    if #found == 0 then
      return
    end
    local hint_of, text_of = {}, {}
    for i, h in ipairs(hints_for(#order)) do
      hint_of[order[i]], text_of[h] = h, order[i]
    end

    local frame = { "\27[?1049h\27[?25l\27[?2026h" }
    for row, line in ipairs(screen) do
      frame[#frame + 1] = ("\27[%d;1H\27[0m\27[2K%s"):format(row, line)
    end
    for _, f in ipairs(found) do
      local h = hint_of[f.text]
      for n, piece in ipairs(f.pieces) do
        local label, rest = "", piece.text
        if n == 1 then
          label, rest = h, piece.text:sub(#h + 1)
        end
        frame[#frame + 1] = ("\27[%d;%dH\27[0;1;30;43m%s\27[0;33;4m%s\27[0m"):format(piece.row, piece.col, label, rest)
      end
    end
    frame[#frame + 1] = "\27[?2026l"
    local file = assert(io.open(fingers_frame, "w"))
    file:write(table.concat(frame))
    file:close()

    local block, layer = cover_pane(
      session,
      target,
      window,
      rect,
      size,
      { "/bin/sh", "-c", fingers_keys, fingers_frame, fingers_ready, rex_cli },
      fingers_ready
    )
    fingers_state = { session = session, target = target, block = block, layer = layer, text_of = text_of, typed = "" }
  end,
})

rex.action({
  name = "fingers_key",
  title = "Type a Fingers Hint",
  args = { key = "string" },
  run = function(ctx, args)
    local st = fingers_state
    if not st then
      return
    end
    st.typed = st.typed .. args.key
    local typed = st.typed:lower()
    if st.text_of[typed] then
      return fingers_finish(st.text_of[typed], st.typed ~= typed)
    end
    for h in pairs(st.text_of) do
      if h:sub(1, #typed) == typed then
        return
      end
    end
    st.typed = ""
  end,
})

rex.action({
  name = "fingers_cancel",
  title = "Cancel Fingers",
  run = function(ctx, args)
    fingers_finish()
  end,
})

rex.bind("ctrl+a>space", "fingers")

rex.bind("ctrl+a>enter", "pane.copy_mode.enter")

-- ctrl+h/j/k/l: move between panes, like vim-tmux-navigator. The key goes to
-- the program instead when it is one of these, so its own splits keep working.
local navigator_passthrough = { nvim = true, vim = true, vi = true, view = true, fzf = true, atuin = true }

rex.action({
  name = "smart_focus",
  title = "Focus Pane or Send Key",
  args = { direction = "string", key = "string" },
  run = function(ctx, args)
    local r = rex.exec({ rex_cli, "do", "com.superlogical.terminal.process", "-s", ctx.session_id, "-b", ctx.block_id })
    local info = r and r.ok and rex.json.decode(r.stdout)
    local name = info and info.foreground and info.foreground.name
    -- Rex reports the foreground group's leader: the shell while a zsh widget
    -- runs atuin or fzf, and nothing once a pipeline's first command (git log |
    -- fzf) has exited. So look through the processes in the terminal's foreground.
    if info and info.child and not navigator_passthrough[name] then
      local ps = rex.exec({
        "/bin/sh",
        "-c",
        'ps -o tpgid=,pgid=,comm= -t "$(ps -o tty= -p "$0")"',
        tostring(info.child.pid),
      })
      for tpgid, pgid, comm in (ps and ps.ok and ps.stdout or ""):gmatch("(%d+)%s+(%d+)%s+([^\n]+)") do
        local program = comm:match("([^/]+)$")
        if tpgid == pgid and navigator_passthrough[program] then
          name = program
        end
      end
    end
    if navigator_passthrough[name] then
      -- Written by the server: the app's pane.send_key stopped reaching nvim.
      -- nvim gets the CSI u form, since a plain ctrl+h is ^H, which terminfo calls backspace.
      local letter = name == "nvim" and args.key:match("^ctrl%+(%a)$")
      if letter then
        rex.exec({ rex_cli, "send", "-s", ctx.session_id, "-b", ctx.block_id, ("\27[%d;5u"):format(letter:byte()) })
      else
        rex.exec({ rex_cli, "send-key", "-s", ctx.session_id, "-b", ctx.block_id, args.key })
      end
    else
      rex.client.queue("pane.focus", { direction = args.direction })
    end
  end,
})
for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("ctrl+" .. key, "smart_focus", { direction = dir, key = "ctrl+" .. key })
end

-- Recent session: Rex reports no session switches, so every switch made
-- through these bindings (and rex-sesh) records the session it leaves.
local last_session_file = os.getenv("HOME") .. "/.local/state/rex/last-session"

local function read_last_session()
  local f = io.open(last_session_file)
  if not f then
    return nil
  end
  local id = f:read("*l")
  f:close()
  return id
end

local function remember_session(id)
  local f = id and io.open(last_session_file, "w")
  if f then
    f:write(id, "\n")
    f:close()
  end
end

rex.action({
  name = "track_then",
  title = "Remember this session, then run an action",
  args = { action = "string", args = "object?" },
  run = function(ctx, args)
    remember_session(ctx.session_id)
    rex.client.queue(args.action, args.args or {})
  end,
})

rex.action({
  name = "session_last",
  title = "Go to Last Session",
  run = function(ctx, args)
    local last = read_last_session()
    if not last or last == ctx.session_id then
      return
    end
    for _, s in ipairs(rex.call("session.list").sessions) do
      if s.session_id == last then
        remember_session(ctx.session_id)
        rex.client.queue("session.select", { session_id = last })
        return
      end
    end
  end,
})
rex.bind("ctrl+a>tab", "session_last")

-- Home session: go to "home", creating it in ~ the first time.
rex.action({
  name = "session_home",
  title = "Go to Home Session",
  run = function(ctx, args)
    local home
    for _, s in ipairs(rex.call("session.list").sessions) do
      if s.label == "home" then
        home = s.session_id
      end
    end
    if not home then
      home = rex.call("session.create", {
        label = "home",
        initial_windows = {
          {
            layout = rex.layout.block({
              flavor = "com.superlogical.terminal.shell",
              options = { cwd = os.getenv("HOME") },
            }),
          },
        },
      }).session_id
    end
    if home ~= ctx.session_id then
      remember_session(ctx.session_id)
      rex.client.queue("session.select", { session_id = home })
    end
  end,
})
rex.bind("ctrl+a>h", "session_home")
