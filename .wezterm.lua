local wezterm = require 'wezterm'
local act = wezterm.action
local config = wezterm.config_builder()

-- Ctrl+C:
--   if text is selected -> copy
--   otherwise -> send normal Ctrl+C to the terminal application
config.keys = {
  -- Codex multiline input: make Shift+Enter behave exactly like Ctrl+J.
  {
    key = 'Enter',
    mods = 'SHIFT',
    action = act.SendKey { key = 'j', mods = 'CTRL' },
  },

  {
    key = 'c',
    mods = 'CTRL',
    action = wezterm.action_callback(function(window, pane)
      local has_selection = window:get_selection_text_for_pane(pane) ~= ''

      if has_selection then
        window:perform_action(
          act.CopyTo 'ClipboardAndPrimarySelection',
          pane
        )
        window:perform_action(act.ClearSelection, pane)
      else
        window:perform_action(
          act.SendKey { key = 'c', mods = 'CTRL' },
          pane
        )
      end
    end),
  },

  {
    key = 'v',
    mods = 'CTRL',
    action = act.PasteFrom 'Clipboard',
  },
}

-- Ctrl+1 through Ctrl+9: switch directly to tabs 1 through 9.
for tab_number = 1, 9 do
  table.insert(config.keys, {
    key = tostring(tab_number),
    mods = 'CTRL',
    action = act.ActivateTab(tab_number - 1),
  })
end

-- Right-click = paste the desktop clipboard.
config.mouse_bindings = {
  {
    event = {
      Down = {
        streak = 1,
        button = 'Right',
      },
    },
    mods = 'NONE',
    action = act.PasteFrom 'Clipboard',
  },
}

return config
