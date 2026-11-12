local SEVERITY_COLORS = {
  normal = "on_surface",
  warning = "primary",
  critical = "error",
}

local fetching = false

local function applyResult(text, tooltip, severity)
  local color = SEVERITY_COLORS[severity] or SEVERITY_COLORS.critical
  barWidget.setGlyph("sparkles")
  barWidget.setText(text)
  barWidget.setColor(color)
  barWidget.setGlyphColor(color)
  barWidget.setTooltip(tooltip)
end

local function refresh()
  if fetching then return end
  fetching = true
  noctalia.runAsync({ noctalia.expandPath(noctalia.getConfig("command")) }, function(result)
    fetching = false
    local lines = {}
    for line in string.gmatch(result.stdout or "", "[^\n]+") do
      table.insert(lines, line)
    end
    if #lines < 3 then
      applyResult("Claude ?", "claude-usage failed (exit " .. tostring(result.exitCode) .. ")", "critical")
      return
    end
    applyResult(lines[1], lines[2], lines[3])
  end)
end

applyResult("Claude …", "Loading usage", "normal")
noctalia.setUpdateInterval((noctalia.getConfig("interval_minutes") or 5) * 60 * 1000)
refresh()

function update()
  refresh()
end

function onClick()
  refresh()
end
