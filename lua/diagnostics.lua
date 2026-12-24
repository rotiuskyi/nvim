-- Diagnostics
--
-- Long messages used to run past the right edge of the window. Inline virtual
-- text is collapsed to a single line and cut to the room actually left on that
-- screen line, while the full message is rendered as virtual lines under the
-- cursor line.

local augroup = vim.api.nvim_create_augroup
local autocmd = vim.api.nvim_create_autocmd

local ELLIPSIS = "…"

local VIRTUAL_TEXT_PREFIX = "●"
local VIRTUAL_TEXT_SPACING = 2
local VIRTUAL_TEXT_SEVERITY = { min = vim.diagnostic.severity.WARN }

-- Hints are dropped from the virtual lines. rust-analyzer reports a warning and
-- its suggestion as two diagnostics anchored at different columns, and the tree
-- Neovim draws orders every diagnostic on the line by column, which pulls those
-- pairs apart and interleaves them with each other. The suggestions are still
-- reachable through the diagnostic float on <leader>d.
local VIRTUAL_LINES_SEVERITY = { min = vim.diagnostic.severity.INFO }

-- Below this many columns of free space the inline message is dropped entirely:
-- the sign column still flags the line, and moving onto it shows the full text.
local MIN_VIRTUAL_TEXT_WIDTH = 12

-- Neovim draws a virtual line as the indent up to the diagnostic's column, then
-- a branch of a box character, four dashes and a space, then the message.
local VIRTUAL_LINES_BRANCH = 6

-- rust-analyzer appends the lint a warning came from, e.g.
-- "`#[warn(unused_mut)]` (part of `#[warn(unused)]`) on by default". It repeats
-- for every warning and says nothing the message does not already say.
local function useful_lines(message)
  local lines = {}
  for line in (message .. "\n"):gmatch("([^\n]*)\n") do
    line = line:gsub("^%s+", ""):gsub("%s+$", "")
    if line ~= "" and not line:match("^`?#%[") then
      table.insert(lines, line)
    end
  end
  return lines
end

local function truncate(text, width)
  if width < 1 or vim.fn.strdisplaywidth(text) <= width then
    return text
  end
  local out = vim.fn.strcharpart(text, 0, width - 1)
  while vim.fn.strchars(out) > 1 and vim.fn.strdisplaywidth(out) > width - 1 do
    out = vim.fn.strcharpart(out, 0, vim.fn.strchars(out) - 1)
  end
  return out .. ELLIPSIS
end

-- A word wider than the whole column runs on until it fits.
local function split_wide(word, width)
  local pieces = {}
  while vim.fn.strdisplaywidth(word) > width do
    local piece = vim.fn.strcharpart(word, 0, width)
    while vim.fn.strchars(piece) > 1 and vim.fn.strdisplaywidth(piece) > width do
      piece = vim.fn.strcharpart(piece, 0, vim.fn.strchars(piece) - 1)
    end
    table.insert(pieces, piece)
    word = word:sub(#piece + 1)
  end
  table.insert(pieces, word)
  return pieces
end

local function wrap(text, width)
  if width < 1 or vim.fn.strdisplaywidth(text) <= width then
    return { text }
  end

  local lines, current = {}, ""
  for word in text:gmatch("%S+") do
    for _, piece in ipairs(split_wide(word, width)) do
      local candidate = current == "" and piece or (current .. " " .. piece)
      if vim.fn.strdisplaywidth(candidate) <= width then
        current = candidate
      else
        if current ~= "" then
          table.insert(lines, current)
        end
        current = piece
      end
    end
  end
  if current ~= "" then
    table.insert(lines, current)
  end

  return #lines > 0 and lines or { text }
end

local function cursor_lnum(bufnr)
  local win = vim.fn.bufwinid(bufnr or vim.api.nvim_get_current_buf())
  if win == -1 then
    return nil
  end
  return vim.api.nvim_win_get_cursor(win)[1] - 1
end

-- Both handlers group diagnostics by the line they start on. vim.diagnostic.get()
-- cannot be used for that: its lnum filter matches anything whose range covers
-- the line, which is a different set as soon as a diagnostic spans lines.
local function starting_on(bufnr, lnum, severity)
  local count = 0
  for _, d in ipairs(vim.diagnostic.get(bufnr, { severity = severity })) do
    if d.lnum == lnum then
      count = count + 1
    end
  end
  return count
end

-- Room left for the message inside a virtual line: the window, less the gutter,
-- the indent Neovim adds to reach the diagnostic's column, the branch it draws
-- there, and one column per further diagnostic stacked on the same line.
local function room_for_virtual_lines(diagnostic)
  local bufnr = diagnostic.bufnr or vim.api.nvim_get_current_buf()
  local win = vim.fn.bufwinid(bufnr)
  if win == -1 then
    return math.huge
  end

  local info = vim.fn.getwininfo(win)[1]
  local gutter = info and info.textoff or 0
  -- measured the way Neovim does it: a column on a tab counts the whole tab
  local indent = math.max(0, vim.fn.virtcol({ diagnostic.lnum + 1, diagnostic.col + 1 }, false, win) - 1)
  local stacked = math.max(1, starting_on(bufnr, diagnostic.lnum, VIRTUAL_LINES_SEVERITY)) - 1

  return vim.api.nvim_win_get_width(win) - gutter - indent - VIRTUAL_LINES_BRANCH - stacked
end

-- Neovim indents a virtual line to its diagnostic's column, so a diagnostic
-- near the right edge has no room left for its message. It is moved left, only
-- as far as the message needs to fit, before Neovim lays it out.
local function pulled_left(diagnostic)
  local width = 0
  for _, line in ipairs(useful_lines(diagnostic.message)) do
    width = math.max(width, vim.fn.strdisplaywidth(line))
  end
  if room_for_virtual_lines(diagnostic) >= width then
    return diagnostic
  end

  local leftmost = vim.tbl_extend("force", diagnostic, { col = 0 })
  local indent = math.max(0, room_for_virtual_lines(leftmost) - width)
  local win = vim.fn.bufwinid(diagnostic.bufnr or vim.api.nvim_get_current_buf())
  local col = math.max(0, vim.fn.virtcol2col(win, diagnostic.lnum + 1, indent + 1) - 1)
  return vim.tbl_extend("force", diagnostic, { col = math.min(col, diagnostic.col) })
end

local show_virtual_lines = vim.diagnostic.handlers.virtual_lines.show
vim.diagnostic.handlers.virtual_lines.show = function(namespace, bufnr, diagnostics, opts)
  show_virtual_lines(namespace, bufnr, vim.tbl_map(pulled_left, diagnostics), opts)
end

-- Mirrors what Neovim's virtual_lines handler puts under the cursor line: the
-- diagnostics starting on it, or, when there are none, every diagnostic whose
-- range covers it. Matching on the start line alone would leave the inline text
-- of a multi-line diagnostic on screen next to its own virtual lines.
local function shown_as_virtual_lines(diagnostic)
  local bufnr = diagnostic.bufnr or vim.api.nvim_get_current_buf()
  local lnum = cursor_lnum(bufnr)
  if not lnum then
    return false
  end
  if starting_on(bufnr, lnum, VIRTUAL_LINES_SEVERITY) > 0 then
    return diagnostic.lnum == lnum
  end
  return diagnostic.end_lnum ~= nil and lnum >= diagnostic.lnum and lnum <= diagnostic.end_lnum
end

-- Neovim gives every diagnostic on a line its own inline chunk and lays them
-- out one after another on the same screen row, so a second message all but
-- guarantees a run past the right edge. Only the most serious one is kept
-- inline; the others show up as virtual lines once the cursor reaches the line,
-- and in full on <leader>d.
local function keeps_inline_text(diagnostic)
  local bufnr = diagnostic.bufnr or vim.api.nvim_get_current_buf()
  local best
  for _, d in ipairs(vim.diagnostic.get(bufnr, { severity = VIRTUAL_TEXT_SEVERITY })) do
    if
      d.lnum == diagnostic.lnum
      and (
        not best
        or d.severity < best.severity
        or (d.severity == best.severity and d.col < best.col)
        or (d.severity == best.severity and d.col == best.col and d.message < best.message)
      )
    then
      best = d
    end
  end
  -- format() is handed a copy, so the winner is matched on its fields
  return best ~= nil
    and best.severity == diagnostic.severity
    and best.col == diagnostic.col
    and best.message == diagnostic.message
end

-- Room between the end of the code on this line and the right edge of the
-- window. What Neovim draws before the message is `spacing` blanks, the prefix,
-- and one separating space.
local function room_for_virtual_text(diagnostic)
  local bufnr = diagnostic.bufnr or vim.api.nvim_get_current_buf()
  local win = vim.fn.bufwinid(bufnr)
  if win == -1 then
    return 0
  end

  local info = vim.fn.getwininfo(win)[1]
  local gutter = info and info.textoff or 0
  local line = vim.api.nvim_buf_get_lines(bufnr, diagnostic.lnum, diagnostic.lnum + 1, false)[1] or ""
  local decoration = VIRTUAL_TEXT_SPACING + vim.fn.strdisplaywidth(VIRTUAL_TEXT_PREFIX) + 1

  return vim.api.nvim_win_get_width(win) - gutter - vim.fn.strdisplaywidth(line) - decoration
end

vim.diagnostic.config({
  virtual_text = {
    severity = VIRTUAL_TEXT_SEVERITY,
    -- Off on purpose: Neovim prepends the source after format() has run, so its
    -- width cannot be budgeted for and it pushed the message off the edge. The
    -- float on <leader>d still names the source.
    source = false,
    prefix = VIRTUAL_TEXT_PREFIX,
    spacing = VIRTUAL_TEXT_SPACING,
    format = function(diagnostic)
      if shown_as_virtual_lines(diagnostic) or not keeps_inline_text(diagnostic) then
        return nil
      end
      local room = room_for_virtual_text(diagnostic)
      if room < MIN_VIRTUAL_TEXT_WIDTH then
        return nil
      end
      return truncate(table.concat(useful_lines(diagnostic.message), " "), room)
    end,
  },
  virtual_lines = {
    current_line = true,
    severity = VIRTUAL_LINES_SEVERITY,
    -- Every newline becomes its own virtual line, and Neovim never wraps one:
    -- it sets virt_lines_overflow to "scroll", so a long message is drawn as a
    -- single row running past the right edge. Wrapping it here to the room
    -- actually left turns that overflow into further rows. The diagnostic has
    -- already been through pulled_left(), so a message that still has to wrap
    -- is one wider than the window.
    format = function(diagnostic)
      local room = room_for_virtual_lines(diagnostic)
      local wrapped = {}
      for _, line in ipairs(useful_lines(diagnostic.message)) do
        vim.list_extend(wrapped, wrap(line, room))
      end
      return table.concat(wrapped, "\n")
    end,
  },
  float = {
    source = true,
    header = "",
    max_width = 100,
    wrap = true,
  },
  severity_sort = true,
})

-- Inline diagnostics are laid out against the room left on the screen line, and
-- that measurement can go stale in two ways.
--
-- virtual_lines renders the cursor line, so the inline text for that line is
-- suppressed above. That decision is made at render time, and inline
-- text is only redrawn when diagnostics change, so the line has to be redrawn
-- when the cursor arrives at or leaves it.
--
-- A server can also answer in more than one namespace -- rust-analyzer sends
-- push and pull diagnostics separately -- and each one renders on its own,
-- unable to see the other's messages when working out how much room is left.
-- Redrawing once they have all landed settles the line.
local reshow_pending = {}

local function reshow(bufnr)
  if reshow_pending[bufnr] then
    return
  end
  reshow_pending[bufnr] = true
  -- long enough to coalesce a burst of namespaces answering one after another
  vim.defer_fn(function()
    reshow_pending[bufnr] = nil
    if vim.api.nvim_buf_is_valid(bufnr) then
      -- redraws every namespace, which is the point: each is re-measured
      -- knowing what the others put on the line
      vim.diagnostic.show(nil, bufnr)
    end
  end, 150)
end

augroup("DiagnosticCursorLine", { clear = true })

autocmd("DiagnosticChanged", {
  group = "DiagnosticCursorLine",
  callback = function(args)
    reshow(args.buf)
  end,
  desc = "Re-measure inline diagnostics once every namespace has answered",
})

autocmd("CursorMoved", {
  group = "DiagnosticCursorLine",
  callback = function(args)
    local lnum = vim.api.nvim_win_get_cursor(0)[1]
    local previous = vim.b[args.buf].diagnostic_rendered_lnum
    if previous == lnum then
      return
    end
    vim.b[args.buf].diagnostic_rendered_lnum = lnum

    -- only worth redrawing when the cursor entered or left a line some
    -- diagnostic covers; a diagnostic can span lines, so its start is not enough
    local function flagged(line)
      if not line then
        return false
      end
      local target = line - 1
      for _, d in ipairs(vim.diagnostic.get(args.buf)) do
        if target >= d.lnum and target <= (d.end_lnum or d.lnum) then
          return true
        end
      end
      return false
    end
    if flagged(lnum) or flagged(previous) then
      vim.diagnostic.show(nil, args.buf)
    end
  end,
  desc = "Keep inline diagnostics off the line shown as virtual lines",
})

autocmd({ "VimResized", "WinResized" }, {
  group = "DiagnosticCursorLine",
  callback = function()
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      local buf = vim.api.nvim_win_get_buf(win)
      if #vim.diagnostic.get(buf) > 0 then
        vim.diagnostic.show(nil, buf)
      end
    end
  end,
  desc = "Re-measure inline diagnostics for the window's new width",
})
