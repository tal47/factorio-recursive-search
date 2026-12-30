-- Record placement. Exports a record to a temp stack, then pastes a blueprint
-- via the clipboard or puts a planner in the player cursor.

---@diagnostic disable: undefined-global
local logger = require("scripts.lib.logger")
local util = require("scripts.lib.util")

local M = {}

local function destroy_inventory(inventory)
  if inventory and inventory.valid then
    inventory.destroy()
  end
end

function M.place_record(player, record)
  if not (player and player.valid and record and record.valid) then
    logger.player(player, "placement.invalid-arguments", {
      has_player = player and player.valid or false,
      has_record = record and record.valid or false
    })
    return false
  end

  local is_planner = util.is_planner(record.type)
  if record.type ~= "blueprint" and not is_planner then
    logger.player(player, "placement.unsupported-record-type", {
      record_type = record.type
    })
    return false
  end

  if record.is_preview then
    logger.player(player, "placement.preview-record-skipped")
    return false
  end

  local export_string = record.export_record()
  if not export_string or export_string == "" then
    logger.player(player, "placement.export-missing")
    return false
  end

  local inventory = game.create_inventory(1)
  local stack = inventory[1]
  if not (stack and stack.valid) then
    destroy_inventory(inventory)
    logger.player(player, "placement.stack-missing")
    return false
  end

  local ok = pcall(function()
    stack.import_stack(export_string)
  end)

  if not ok then
    destroy_inventory(inventory)
    logger.player(player, "placement.import-failed")
    return false
  end

  if not stack.valid_for_read then
    destroy_inventory(inventory)
    logger.player(player, "placement.import-empty")
    return false
  end

  ok = pcall(function()
    if is_planner then
      -- A temporary cursor item disappears when cleared instead of landing in
      -- the inventory, like a pasted blueprint
      if not player.clear_cursor() then error("cursor is not empty") end
      if not player.cursor_stack.set_stack(stack) then error("cursor stack refused") end
      player.cursor_stack_temporary = true
    else
      player.clear_cursor()
      player.add_to_clipboard(stack)
      player.activate_paste()
    end
  end)

  destroy_inventory(inventory)
  if not ok then
    logger.player(player, "placement.clipboard-failed")
    return false
  end

  logger.player(player, "placement.completed")
  return true
end

return M
