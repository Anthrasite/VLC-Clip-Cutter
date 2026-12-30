-------------------------------------------------------------------------------
-- Global variables -----------------------------------------------------------
-------------------------------------------------------------------------------

local dlg
local start_input
local end_input
local info_label
local status_label
local timeline_label

-------------------------------------------------------------------------------
-- Hooks ----------------------------------------------------------------------
-------------------------------------------------------------------------------

-- Extension metadata ---------------------------------------------------------

function descriptor()
    return {
        title = "Clip Cutter",
        version = "2.0",
        author = "dreamcatcher45",
        shortdesc = "Clip Cutter",
        description = "Cut video clips with a floating control panel. Requires ffmpeg.",
        capabilities = { "menu" }
    }
end

-- Extension lifecycle --------------------------------------------------------

local create_panel

function activate()
    create_panel()
end

local destroy_panel

function deactivate()
    destroy_panel()
end

function close()
    vlc.deactivate()
end

-- Menu entries/actions -------------------------------------------------------

function menu()
    return { "Show Panel", "Set Start", "Set End", "Save Clip" }
end

local on_set_start
local on_set_end
local on_save

function trigger_menu(id)
    if id == 1 then
        create_panel()
    elseif id == 2 then
        on_set_start()
    elseif id == 3 then
        on_set_end()
    elseif id == 4 then
        on_save()
    end
end

-------------------------------------------------------------------------------
-- Helpers --------------------------------------------------------------------
-------------------------------------------------------------------------------

-- Determines if the OS is Windows based on the first line in the Lua package library.
local function is_windows()
    return package.config:sub(1, 1) == "\\"
end

-- Displays a message to the center of the screen.
local function osd(text)
    vlc.osd.message(text, vlc.osd.channel_register(), "center", 1500 * 1000)
end

-- Updates the status text on the dialog window.
local function set_status(text)
    if status_label then status_label:set_text(text) end
end

-- Converts microseconds to a readable timestamp "HH:MM:SS.mmm".
local function fmt_us(us)
    if not us or us < 0 then
        us = 0
    end

    local ms = math.floor(us / 1000 + 0.5)
    local h = math.floor(ms / 3600000)
    local m = math.floor((ms % 3600000) / 60000)
    local s = (ms % 60000) / 1000
    return string.format("%02d:%02d:%06.3f", h, m, s)
end

-- Converts a readable timestamp ("HH:MM:SS[.mmm]", "MM:SS[.mmm]", or "SS[.mmm]") into microseconds (or nil).
local function parse_ts(str)
    if not str then
        return nil
    end

    -- Trim whitespace
    str = str:match("^%s*(.-)%s*$")

    local function to_us(seconds)
        return math.floor(seconds * 1000000 + 0.5)
    end

    -- Try to parse "HH:MM:SS[.mmm]"
    local h, m, s = str:match("^(%d+):(%d+):(%d+%.?%d*)$")
    if h then
        return to_us(tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s))
    end

    -- Try to parse "MM:SS[.mmm]"
    local m2, s2 = str:match("^(%d+):(%d+%.?%d*)$")
    if m2 then
        return to_us(tonumber(m2) * 60 + tonumber(s2))
    end

    -- Try to parse "SS[.mmm]"
    if str:match("^%d+%.?%d*$") then
        return to_us(tonumber(str))
    end

    return nil
end

-- Retrieves a variable from the current video.
local function get_vlc_video_var(name)
    local input = vlc.object.input()
    if not input then
        return nil
    end

    return vlc.var.get(input, name)
end

-- Returns the current playback position in microseconds.
local function current_time_us()
    return get_vlc_video_var("time")
end

-- Returns the duration of the current video in microseconds.
local function duration_us()
    return get_vlc_video_var("length")
end

-- Returns the file path of the video that is playing, or nil and an error message.
local function source_path()
    local item = vlc.input.item()
    if not item then
        return nil, "No media playing"
    end

    local uri = item:uri()
    if not uri or not uri:match("^file://") then
        return nil, "Only local files can be cut"
    end

    local path = vlc.strings.decode_uri(uri)
    if is_windows() then
        path = path:gsub("^file:///", ""):gsub("^file://", "//"):gsub("/", "\\")
    else
        path = path:gsub("^file://", "")
    end

    return path
end

-- Tries to locate ffmpeg from common install locations.
local function find_ffmpeg()
    local candidates = {}

    if is_windows() then
        local localappdata = os.getenv("LOCALAPPDATA")
        if localappdata then
            table.insert(candidates, localappdata .. "\\Microsoft\\WinGet\\Links\\ffmpeg.exe")
        end
        table.insert(candidates, "C:\\ProgramData\\chocolatey\\bin\\ffmpeg.exe")
        table.insert(candidates, "C:\\ffmpeg\\bin\\ffmpeg.exe")
        table.insert(candidates, "C:\\Program Files\\ffmpeg\\bin\\ffmpeg.exe")
    else
        table.insert(candidates, "/opt/homebrew/bin/ffmpeg")
        table.insert(candidates, "/usr/local/bin/ffmpeg")
        table.insert(candidates, "/usr/bin/ffmpeg")
    end

    for _, p in ipairs(candidates) do
        local f = io.open(p, "rb")
        if f then
            f:close()
            return p
        end
    end

    -- If it couldn't be located, assume it'll be found on the PATH
    return "ffmpeg"
end

-------------------------------------------------------------------------------
-- Actions --------------------------------------------------------------------
-------------------------------------------------------------------------------

-- Update the coloured timeline showing the start and end points.
local function update_timeline(start_point, end_point)
    local len = duration_us()
    if not len or len <= 0 then
        return ""
    end

    local width = 500
    local marker_width = 3

    local function position(t)
        local fraction = math.max(0, math.min(t / len, 1))
        return math.floor(fraction * (width - marker_width) + 0.5)
    end

    local markers = {}
    if start_point then table.insert(markers, { x = position(start_point), color = "green" }) end
    if end_point then table.insert(markers, { x = position(end_point), color = "red" }) end
    table.sort(markers, function(a, b) return a.x < b.x end)

    local cells = {}
    local used = 0
    local function add_cell(w, color)
        if w > 0 then
            table.insert(cells, string.format('<td width="%d" bgcolor="%s"></td>', w, color))
            used = used + w
        end
    end

    local has_clip = start_point and end_point and end_point > start_point
    for _, m in ipairs(markers) do
        local fill = (has_clip and m.color == "red") and "orange" or "gray"
        add_cell(m.x - used, fill)
        add_cell(marker_width, m.color)
    end
    add_cell(width - used, "gray")

    return '<table cellspacing="0" cellpadding="0"><tr>' .. table.concat(cells) .. '</tr></table>'
end

-- Updates the info label with the current clip length.
local function update_info()
    if not info_label then
        return
    end

    local s = parse_ts(start_input:get_text())
    local e = parse_ts(end_input:get_text())

    if timeline_label then
        timeline_label:set_text(update_timeline(s, e))
    end

    if s and e and e > s then
        info_label:set_text("Clip length: " .. fmt_us(e - s))
    else
        info_label:set_text("Clip length: --")
    end
end

-- Updates the specified widget box based on the current playback position.
local function set_point(widget, name)
    if not widget then
        return
    end

    local t = current_time_us()
    if not t then
        set_status("No media playing.")
        osd("No media playing")
        return
    end

    widget:set_text(fmt_us(t))
    set_status(name .. " point set.")

    update_info()
end

function on_set_start() set_point(start_input, "Start") end
function on_set_end() set_point(end_input, "End") end

-- Modify the specified widget box by the specified amount.
local function nudge(widget, delta_us)
    if not widget then
        return
    end

    local t = parse_ts(widget:get_text())
    if not t then
        set_status("Invalid time format (use HH:MM:SS.mmm).")
        return
    end

    t = math.max(t + delta_us, 0)

    local len = duration_us()
    if len and len > 0 then
        t = math.min(t, len)
    end

    widget:set_text(fmt_us(t))
    update_info()
end

local function on_start_minus() nudge(start_input, -1000000) end
local function on_start_plus() nudge(start_input, 1000000) end
local function on_end_minus() nudge(end_input, -1000000) end
local function on_end_plus() nudge(end_input, 1000000) end

-- Moves the playback to the time in the specified widget box.
local function jump_to(widget)
    if not widget then
        return
    end

    local t = parse_ts(widget:get_text())
    if not t then
        set_status("Invalid time format (use HH:MM:SS.mmm).")
        return
    end

    local input = vlc.object.input()
    if not input then
        set_status("No media playing.")
        osd("No media playing")
        return
    end

    local len = duration_us()
    if len and len > 0 then
        t = math.min(t, len)
    end
    vlc.var.set(input, "time", t)
end

local function on_goto_start() jump_to(start_input) end
local function on_goto_end() jump_to(end_input) end

-- Advances a timestamp by offset_us if the name of the video starts with "YYYY-MM-DD HH-MM-SS".
local function shift_timestamp(name, offset_us)
    local year, month, day, hour, min, sec, rest = name:match("^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d)%-(%d%d)%-(%d%d)(.*)$")

    if not year then
        return name
    end

    local time = os.time({
        year = tonumber(year), month = tonumber(month), day = tonumber(day),
        hour = tonumber(hour), min = tonumber(min), sec = tonumber(sec)
    })
    if not time then
        return name
    end

    local seconds = math.floor(offset_us / 1000000)
    return os.date("%Y-%m-%d %H-%M-%S", time + seconds) .. rest
end

-- Runs FFmpeg in the background to export a clip.
function on_save()
    if not start_input or not end_input then
        return
    end

    local path, err = source_path()
    if not path then
        set_status(err .. ".")
        osd(err)
        return
    end

    local s = parse_ts(start_input:get_text())
    local e = parse_ts(end_input:get_text())

    if not s or not e then
        set_status("Set both start and end points first.")
        return
    end

    if e <= s then
        set_status("End point must be after start point.")
        return
    end

    local len = duration_us()
    if len and len > 0 and (s >= len or e > len + 1000) then
        set_status("End point is past the end of the video.")
        return
    end

    local dir, name, ext = path:match("^(.*[/\\])([^/\\]-)%.([^.%/\\]+)$")
    if not dir then
        dir, name = path:match("^(.*[/\\])([^/\\]+)$")
        ext = "mkv"
    end
    local out = dir .. shift_timestamp(name, s) .. "_clip_" .. os.date("%Y%m%d_%H%M%S") .. "." .. ext

    local function quote_cmd(c)
        if is_windows() then
            return '"' .. c .. '"'
        end

        return "'" .. c:gsub("'", "'\\''") .. "'"
    end

    local ffmpeg = find_ffmpeg()
    local cmd = string.format(
        '%s -nostdin -y -ss %s -to %s -i %s -c copy %s',
        quote_cmd(ffmpeg), fmt_us(s), fmt_us(e), quote_cmd(path), quote_cmd(out))

    local full_cmd
    if is_windows() then
        full_cmd = 'start "" /b ' .. cmd
    else
        full_cmd = cmd .. " >/dev/null 2>&1 &"
    end

    vlc.msg.info("[clip_cutter] running: " .. full_cmd)
    os.execute(full_cmd)

    set_status("Saving: " .. out)
    osd("Clip is being saved next to the source video")
end

-------------------------------------------------------------------------------
-- Panel ----------------------------------------------------------------------
-------------------------------------------------------------------------------

function create_panel()
    if dlg then
        dlg:show()
        return
    end
    dlg = vlc.dialog("Clip Cutter")

    dlg:add_button("Set &Start", on_set_start, 1, 1, 1, 1)
    start_input = dlg:add_text_input("00:00:00.000", 2, 1, 2, 1)
    dlg:add_button("-1s", on_start_minus, 4, 1, 1, 1)
    dlg:add_button("+1s", on_start_plus, 5, 1, 1, 1)
    dlg:add_button("Go", on_goto_start, 6, 1, 1, 1)

    dlg:add_button("Set &End", on_set_end, 1, 2, 1, 1)
    end_input = dlg:add_text_input("00:00:00.000", 2, 2, 2, 1)
    dlg:add_button("-1s", on_end_minus, 4, 2, 1, 1)
    dlg:add_button("+1s", on_end_plus, 5, 2, 1, 1)
    dlg:add_button("Go", on_goto_end, 6, 2, 1, 1)

    dlg:add_button("Save &Clip", on_save, 1, 3, 1, 1)
    info_label = dlg:add_label("Clip length: --", 2, 3, 2, 1)

    timeline_label = dlg:add_label("", 1, 4, 6, 1)

    status_label = dlg:add_label("Set a start and end point to begin.", 1, 5, 6, 1)

    update_info()

    dlg:show()
end

function destroy_panel()
    if dlg then
        local d = dlg
        dlg = nil
        start_input = nil
        end_input = nil
        info_label = nil
        status_label = nil
        timeline_label = nil
        pcall(function() d:delete() end)
    end
end
