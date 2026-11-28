-- ============================================================
--   DRAWPresetBar.lua
--   The PRESETS bar of the DRAW tab (a combo with the presets, Save, folder button, unsaved-changes and overwrite questions).
--   It was part of ReaNvelopes' own DRAW panel; since 28 November 2026 the panel is sailok's (lib/DRAW/DRAWPanel.lua), which has no presets,
--   so the bar lives here and works on the state of that panel through DRAWPresets.
-- ============================================================
local M = {}

local Theme       = require("Theme")
local T           = Theme
local Widgets     = require("Widgets")
local Logger      = require("Logger")
local DRAWPresets = require("DRAWPresets")

local function stateFingerprint() return DRAWPresets.fingerprint() end

-- ── Preset state ──────────────────────────────────────────────
local _preset_list       = {}
local _preset_sel        = ""
local _preset_name_buf   = ""
local _preset_list_dirty = true
local _preset_modified   = false
local _preset_snapshot   = ""
local _snapshot_ready    = false
local _unsaved_action    = nil
local _preset_overwrite_name = nil

local function drawFolderIcon(dl, x, y, h, col)
    local w  = math.floor(h * 1.2)
    local th = math.floor(h * 0.35)
    local tw = math.floor(w * 0.45)
    reaper.ImGui_DrawList_AddRectFilled(dl, x, y+th, x+w, y+h, col, 1.0)
    reaper.ImGui_DrawList_AddRectFilled(dl, x, y+th, x+tw, y+th+1, col, 1.0)
end

-- ── Preset bar ────────────────────────────────────────────────
function M.draw(ctx)
    local dl  = reaper.ImGui_GetWindowDrawList(ctx)
    local avw = select(1, reaper.ImGui_GetContentRegionAvail(ctx))

    if _preset_list_dirty then
        _preset_list = DRAWPresets.list()
        _preset_list_dirty = false
        local found = false
        for _, n in ipairs(_preset_list) do
            if n == _preset_sel then found = true; break end
        end
        if not found and _preset_sel ~= "" then _preset_sel = "" end
    end
    if not _snapshot_ready then
        _preset_snapshot = stateFingerprint()
        _snapshot_ready  = true
    end
    _preset_modified = (stateFingerprint() ~= _preset_snapshot)

    local btn_w  = 52; local gap = 4
    local combo_w = math.max(60, avw - btn_w*2 - gap*2)
    local open_save_popup     = false
    local _open_unsaved_popup = false

    local VI_ON_BRD = Widgets.VI_BRD
    local VI_ON_HOV = Widgets.VI_HOV

    local function saveWithFileDialog()
        if not reaper.JS_Dialog_BrowseForSaveFile then return nil, "no_js_api" end
        local dir     = DRAWPresets.getDir() or ""
        local initial = (_preset_sel ~= "") and (_preset_sel:match("([^/]+)$") or _preset_sel) or ""
        local ok, path = reaper.JS_Dialog_BrowseForSaveFile("Save DRAW Preset", dir, initial, "Lua preset\0*.lua\0\0")
        if ok ~= 1 or not path or path == "" then return nil, "cancelled" end
        local dir_n  = dir:gsub("\\", "/")
        local path_n = path:gsub("\\", "/")
        local rel
        if dir_n ~= "" and path_n:sub(1, #dir_n):lower() == dir_n:lower() then
            rel = path_n:sub(#dir_n + 1)
        else
            rel = path_n:match("([^/]+)$") or ""
        end
        rel = rel:gsub("%.lua$", ""):gsub("^/+", "")
        if rel == "" then return nil, "empty" end
        local saved, err = DRAWPresets.save(rel, true)
        if saved then
            _preset_sel = saved; _preset_modified = false
            _preset_list_dirty = true; _preset_snapshot = stateFingerprint()
            Logger.ok("Saved '" .. saved .. "'")
            return saved
        end
        Logger.error("Save failed: " .. (err or "?"))
        return nil, err
    end

    Widgets.pushComboStyle(ctx)
    reaper.ImGui_SetNextItemWidth(ctx, combo_w)
    local pfx_cur = _preset_modified and "* " or (_preset_sel ~= "" and "> " or "")
    local preview = pfx_cur .. (_preset_sel ~= "" and _preset_sel or "Default")

    if reaper.ImGui_BeginCombo(ctx, "##dpcombo", preview) then
        local root_items   = {}
        local folder_map   = {}
        local folder_order = {}
        for _, name in ipairs(_preset_list) do
            local folder = name:match("^(.+)/[^/]+$")
            if folder then
                if not folder_map[folder] then
                    folder_map[folder] = {}
                    folder_order[#folder_order+1] = folder
                end
                folder_map[folder][#folder_map[folder]+1] = name
            else
                root_items[#root_items+1] = name
            end
        end
        local sel_folder = _preset_sel ~= "" and _preset_sel:match("^(.+)/[^/]+$") or nil

        local function doLoad(name)
            if _preset_modified then
                _unsaved_action = {type="load", arg=name}
                _open_unsaved_popup = true
            else
                local ok, err = DRAWPresets.load(name)
                if ok then
                    _preset_sel = name; _preset_snapshot = stateFingerprint()
                else Logger.error("Load: " .. (err or "?")) end
            end
        end

        local dl2     = reaper.ImGui_GetWindowDrawList(ctx)
        local fh2     = reaper.ImGui_GetFrameHeight(ctx)
        local icon_h  = math.floor(fh2 * 0.52)
        local icon_col = T.hx(T.C_CFG_BASE, 0.55)

        for _, folder in ipairs(folder_order) do
            local has_sel = (sel_folder == folder)
            local pfx = has_sel and (_preset_modified and "* " or "> ") or "  "
            if reaper.ImGui_BeginMenu(ctx, "     " .. pfx .. folder) then
                for _, name in ipairs(folder_map[folder]) do
                    local display_name = name:match("[^/]+$") or name
                    local is_cur = (name == _preset_sel)
                    local p = is_cur and (_preset_modified and "* " or "> ") or "  "
                    if is_cur then reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), T.hx("#FFFFFF")) end
                    if reaper.ImGui_Selectable(ctx, p..display_name.."##dps_"..name, is_cur) then doLoad(name) end
                    if is_cur then reaper.ImGui_PopStyleColor(ctx); reaper.ImGui_SetItemDefaultFocus(ctx) end
                end
                reaper.ImGui_EndMenu(ctx)
            end
            local bx2, by2 = reaper.ImGui_GetItemRectMin(ctx)
            local _, bh2   = reaper.ImGui_GetItemRectSize(ctx)
            drawFolderIcon(dl2, bx2 + 2, by2 + math.floor((bh2 - icon_h) * 0.5), icon_h, icon_col)
        end

        if #folder_order > 0 and #root_items > 0 then reaper.ImGui_Separator(ctx) end
        for _, name in ipairs(root_items) do
            local is_cur = (name == _preset_sel)
            local p = is_cur and (_preset_modified and "* " or "> ") or "  "
            if is_cur then reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), T.hx("#FFFFFF")) end
            if reaper.ImGui_Selectable(ctx, p..name.."##dps_"..name, is_cur) then doLoad(name) end
            if is_cur then reaper.ImGui_PopStyleColor(ctx); reaper.ImGui_SetItemDefaultFocus(ctx) end
        end

        if #_preset_list == 0 then reaper.ImGui_TextDisabled(ctx, "(no presets)") end
        reaper.ImGui_Separator(ctx)
        if reaper.ImGui_Selectable(ctx, "+ Save as...##dpsas", false) then
            local _, reason = saveWithFileDialog()
            if reason == "no_js_api" then _preset_name_buf = ""; open_save_popup = true end
        end
        reaper.ImGui_EndCombo(ctx)
    end

    Widgets.popComboStyle(ctx)
    if _open_unsaved_popup then reaper.ImGui_OpenPopup(ctx, "##dunsaved_warn") end
    reaper.ImGui_SameLine(ctx, 0, gap)

    reaper.ImGui_PushStyleVar(ctx,   reaper.ImGui_StyleVar_FrameRounding(),   4)
    reaper.ImGui_PushStyleVar(ctx,   reaper.ImGui_StyleVar_FrameBorderSize(), 1.0)
    reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Button(),        T.hx(T.C_BG_PANEL2))
    reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_ButtonHovered(), T.hx(VI_ON_BRD, 0.85))
    reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_ButtonActive(),  T.hx(VI_ON_HOV, 0.72))
    reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Border(),        T.hx(VI_ON_BRD, 0.35))

    -- Init button
    do
        local fh = reaper.ImGui_GetFrameHeight(ctx)
        local ibx, iby = reaper.ImGui_GetCursorScreenPos(ctx)
        local i_hov = reaper.ImGui_IsMouseHoveringRect(ctx, ibx, iby, ibx+btn_w, iby+fh)
        reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(),
            i_hov and T.hx(T.C_TXT_PRI) or T.hx(T.C_CFG_BASE, 0.88))
        if reaper.ImGui_Button(ctx, "Init##dinitbtn", btn_w, 0) then
            if _preset_modified then
                _unsaved_action = {type="init"}
                reaper.ImGui_OpenPopup(ctx, "##dunsaved_warn")
            else
                DRAWPresets.initDefaults()
                _preset_sel = ""; _preset_snapshot = stateFingerprint()
                Logger.ok("Reset to defaults")
            end
        end
        reaper.ImGui_PopStyleColor(ctx, 1)
    end

    reaper.ImGui_SameLine(ctx, 0, gap)

    -- Save button
    do
        local fh = reaper.ImGui_GetFrameHeight(ctx)
        local sbx, sby = reaper.ImGui_GetCursorScreenPos(ctx)
        local s_hov = reaper.ImGui_IsMouseHoveringRect(ctx, sbx, sby, sbx+btn_w, sby+fh)
        reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(),
            s_hov and T.hx(T.C_TXT_PRI) or T.hx(T.C_CFG_BASE, 0.88))
        if reaper.ImGui_Button(ctx, "Save##dpsavebtn", btn_w, 0) then
            local _, reason = saveWithFileDialog()
            if reason == "no_js_api" then _preset_name_buf = ""; open_save_popup = true end
        end
        reaper.ImGui_PopStyleColor(ctx, 1)
    end

    reaper.ImGui_PopStyleColor(ctx, 4)
    reaper.ImGui_PopStyleVar(ctx, 2)

    -- Unsaved popup
    if reaper.ImGui_BeginPopup(ctx, "##dunsaved_warn") then
        reaper.ImGui_Text(ctx, "Unsaved changes — discard?")
        reaper.ImGui_Separator(ctx)
        if reaper.ImGui_Button(ctx, "Discard##ddiscard", 80, 0) then
            if _unsaved_action then
                if _unsaved_action.type == "load" then
                    local ok, err = DRAWPresets.load(_unsaved_action.arg)
                    if ok then
                        _preset_sel = _unsaved_action.arg
                        _preset_snapshot = stateFingerprint()
                    else Logger.error("Load: " .. (err or "?")) end
                elseif _unsaved_action.type == "init" then
                    DRAWPresets.initDefaults()
                    _preset_sel = ""; _preset_snapshot = stateFingerprint()
                end
                _unsaved_action = nil
            end
            reaper.ImGui_CloseCurrentPopup(ctx)
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, "Cancel##dcancel", 80, 0) then
            _unsaved_action = nil
            reaper.ImGui_CloseCurrentPopup(ctx)
        end
        reaper.ImGui_EndPopup(ctx)
    end

    -- Save modal fallback
    if open_save_popup then reaper.ImGui_OpenPopup(ctx, "##dpsave_modal") end
    if reaper.ImGui_BeginPopupModal(ctx, "##dpsave_modal", nil,
        reaper.ImGui_WindowFlags_AlwaysAutoResize()) then
        reaper.ImGui_Text(ctx, "Preset name:")
        reaper.ImGui_SetNextItemWidth(ctx, 200)
        local changed, new_buf = reaper.ImGui_InputText(ctx, "##dpname", _preset_name_buf)
        if changed then _preset_name_buf = new_buf end
        reaper.ImGui_Separator(ctx)
        if reaper.ImGui_Button(ctx, "Save##dpmodalsave", 80, 0) then
            if _preset_name_buf ~= "" then
                if DRAWPresets.exists(_preset_name_buf) then
                    _preset_overwrite_name = _preset_name_buf
                else
                    local saved, err = DRAWPresets.save(_preset_name_buf, false)
                    if saved then
                        _preset_sel = saved; _preset_modified = false
                        _preset_list_dirty = true; _preset_snapshot = stateFingerprint()
                        Logger.ok("Saved '" .. saved .. "'")
                    else Logger.error("Save failed: " .. (err or "?")) end
                    reaper.ImGui_CloseCurrentPopup(ctx)
                end
            end
        end
        reaper.ImGui_SameLine(ctx)
        if reaper.ImGui_Button(ctx, "Cancel##dpmodalcancel", 80, 0) then
            reaper.ImGui_CloseCurrentPopup(ctx)
        end
        if _preset_overwrite_name then
            reaper.ImGui_Text(ctx, "'" .. _preset_overwrite_name .. "' exists. Overwrite?")
            if reaper.ImGui_Button(ctx, "Overwrite##dpow", 80, 0) then
                local s2, e2 = DRAWPresets.save(_preset_overwrite_name, true)
                if s2 then
                    _preset_sel = s2; _preset_list_dirty = true
                    _preset_snapshot = stateFingerprint()
                else Logger.error("Overwrite failed: " .. (e2 or "?")) end
                _preset_overwrite_name = nil
                reaper.ImGui_CloseCurrentPopup(ctx)
            end
            reaper.ImGui_SameLine(ctx)
            if reaper.ImGui_Button(ctx, "Cancel##dpowcancel", 80, 0) then
                _preset_overwrite_name = nil
            end
        end
        reaper.ImGui_EndPopupModal(ctx)
    end
end

return M
