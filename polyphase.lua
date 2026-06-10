-- POLYPHASE
-- Granular phasing for monome norns
-- Built on the Glut engine by @artfwo
-- Adapted from Steve Reich's phasing technique
--
-- Four granular voices play back the same sample at subtly different speeds.
-- The drift between them generates evolving, overlapping phase patterns.
-- Voices 5-7 are intentionally left free for a future record/dub layer.
--
-- Grid (optional, 128x8):
--   Row 1:    [PLAY ALL] [STOP ALL] [RESYNC] ............
--   Rows 2-5: per-voice [GATE] [phase bar cols 3-16]
--
-- MIDI control:
--   16n faderbank (auto-detected at launch, CC 32-47):
--     faders 1-4  : voice 1-4 drift (bipolar: centre = parity)
--     faders 5-8  : voice 1-4 level
--     faders 9-14 : unassigned
--     fader 15    : master speed
--     fader 16    : reverb mix
--   generic controller (fixed CC 1-8):
--     CC 1-4 : voice 1-4 drift (bipolar: 63/64 = parity)
--     CC 5-8 : voice 1-4 level
--     (master speed + reverb via params / encoders)
--   (toggle auto-bind in params > control; use norns MIDI map for other layouts)
--
-- Norns:
--   enc1: select voice          key2: resync all voices
--   enc2: selected voice drift   key3: gate all on/off
--   enc3: selected voice level

engine.name = "Glut"

local g = grid.connect()
local m = midi.connect()

-- -------------------------
-- STATE
-- -------------------------

local NUM_VOICES = 4

local sample_loaded = false
local running       = false
local has_grid      = false
local has_midi      = false
local current_voice = 1

local master_speed = 1.0
local redraw_tick  = 0
local phase_polls  = nil

-- Global grain settings (shared across all voices)
local grain = {
  size    = 0.1,   -- seconds
  density = 20,    -- hz
  jitter  = 0.0,
  spread  = 0.0,
  pitch   = 1.0,
}

local reverb_mix = 0.2

-- Per-voice
local voices = {}
for i = 1, NUM_VOICES do
  voices[i] = {
    gate   = false,
    speed  = 1.0,
    drift  = (i - 1) * 0.002,  -- small initial spread for phasing
    level  = 1.0,
    pan    = -0.6 + (i - 1) * 0.4,
    phase  = 0.0,              -- reported by engine poll (0-1)
  }
end

-- -------------------------
-- ENGINE HELPERS
-- -------------------------

local function send_voice_speed(i)
  engine.speed(i, master_speed + voices[i].drift)
end

local function send_all_speeds()
  for i = 1, NUM_VOICES do send_voice_speed(i) end
end

local function send_voice_level(i)
  engine.volume(i, voices[i].level)
end

local function send_grain()
  for i = 1, NUM_VOICES do
    engine.size(i, grain.size)
    engine.density(i, grain.density)
    engine.jitter(i, grain.jitter)
    engine.spread(i, grain.spread)
    engine.pitch(i, grain.pitch)
  end
end

local function gate_voice(i, on)
  voices[i].gate = on
  engine.gate(i, on and 1 or 0)
end

local function load_sample(path)
  for i = 1, NUM_VOICES do
    engine.read(i, path)
    engine.pan(i, voices[i].pan)
    send_voice_speed(i)
    send_voice_level(i)
  end
  send_grain()
  engine.reverb_mix(reverb_mix)
  sample_loaded = true
end

-- -------------------------
-- SCREEN
-- -------------------------

function redraw()
  redraw_tick = (redraw_tick + 1) % 60
  screen.clear()

  if not sample_loaded then
    screen.level(3)
    screen.font_face(1)
    screen.font_size(8)
    screen.move(128, 8)
    screen.text_right("polyphase")
    screen.level(4)
    screen.move(8, 36)
    screen.text("params > select sample")
    screen.update()
    return
  end

  -- Voice bars
  local BAR_H = 9
  local GAP   = 3
  local LEFT  = 2
  local WIDTH = 124
  local top   = 14

  for i = 1, NUM_VOICES do
    local ty = top + (i - 1) * (BAR_H + GAP)
    local head_x = LEFT + math.floor(voices[i].phase * (WIDTH - 1))

    -- Bar background
    screen.level(voices[i].gate and 2 or 1)
    screen.rect(LEFT, ty, WIDTH, BAR_H)
    screen.fill()

    -- Played portion (to playhead) at half brightness
    if voices[i].gate then
      screen.level(5)
      screen.rect(LEFT, ty, math.max(1, head_x - LEFT), BAR_H)
      screen.fill()
    end

    -- Selected voice outline
    if i == current_voice then
      screen.level(8)
      screen.rect(LEFT - 1, ty - 1, WIDTH + 2, BAR_H + 2)
      screen.stroke()
    end

    -- Playhead vertical line
    if voices[i].gate then
      screen.level(15)
      screen.rect(head_x, ty, 1, BAR_H)
      screen.fill()
    end
  end

  -- Title
  screen.level(3)
  screen.font_face(1)
  screen.font_size(8)
  screen.move(128, 8)
  screen.text_right("polyphase")

  if not running then
    screen.level(4)
    screen.move(2, 8)
    screen.text("||")
  end

  screen.update()
end

-- -------------------------
-- GRID
-- -------------------------

local function grid_redraw()
  if not has_grid or not g then return end
  g:all(0)

  -- Row 1: transport
  g:led(1, 1, running and 15 or 6)
  g:led(2, 1, 6)
  g:led(3, 1, 6)

  -- Rows 2-5: voices
  for i = 1, NUM_VOICES do
    local row = i + 1
    g:led(1, row, voices[i].gate and 15 or 4)
    local filled = math.floor(voices[i].phase * 14)
    for col = 1, 14 do
      g:led(2 + col, row, col <= filled and 7 or 2)
    end
  end

  g:refresh()
end

function g.key(x, y, z)
  if z == 0 or not has_grid then return end

  if y == 1 then
    if x == 1 then
      -- play all
      running = true
      for i = 1, NUM_VOICES do gate_voice(i, true) end
    elseif x == 2 then
      -- stop all
      running = false
      for i = 1, NUM_VOICES do gate_voice(i, false) end
    elseif x == 3 then
      -- resync
      for i = 1, NUM_VOICES do engine.seek(i, 0) end
    end
    return
  end

  local i = y - 1
  if i >= 1 and i <= NUM_VOICES then
    if x == 1 then
      gate_voice(i, not voices[i].gate)
    elseif x >= 3 and x <= 16 then
      -- seek to position within voice
      local pos = (x - 3) / 13.0
      engine.seek(i, pos)
    end
  end
end

-- -------------------------
-- MIDI  (16n auto-bind + generic fallback)
-- -------------------------

-- The 16n faderbank transmits CC 32-47 on channel 1 by default and
-- enumerates as a device named "16n". When detected at launch we bind
-- its 16 faders to polyphase parameters automatically.
--
-- 16n fader -> function:
--   1-4   (CC 32-35): voice 1-4 drift (bipolar, 63/64 = parity)
--   5-8   (CC 36-39): voice 1-4 level
--   9-14  (CC 40-45): unassigned (free for the future dub layer)
--   15    (CC 46):    master speed
--   16    (CC 47):    reverb mix
--
-- Any other controller uses a fixed CC 1-8 block (drift then level);
-- use the norns MIDI map (params) for controllers that can't send CC 1-8.

local is_16n = false  -- true if the connected device is a 16n

-- Shared CC actions, reused by both the 16n map and the generic map
local function cc_voice_level(i, val)
  voices[i].level = val
  if sample_loaded then send_voice_level(i) end
end

local function cc_voice_drift(i, raw)
  -- Bipolar: 63/64 = parity, above = forward to +4x, below = reverse to -4x
  local rate
  if raw == 63 or raw == 64 then
    rate = master_speed
  elseif raw > 64 then
    rate = master_speed + ((raw - 64) / 63.0) * (4.0 - master_speed)
  else
    rate = -((63 - raw) / 63.0) * 4.0
  end
  voices[i].drift = rate - master_speed
  if sample_loaded then send_voice_speed(i) end
end

local function cc_master_speed(val)
  master_speed = 0.25 + val * 1.75
  if sample_loaded then send_all_speeds() end
end

local function cc_reverb(val)
  reverb_mix = val
  if sample_loaded then engine.reverb_mix(reverb_mix) end
end

-- 16n layout (CC 32-47)
--   faders 1-4  (CC 32-35): voice 1-4 drift
--   faders 5-8  (CC 36-39): voice 1-4 level
--   faders 9-14 (CC 40-45): unassigned
--   fader 15    (CC 46):     master speed
--   fader 16    (CC 47):     reverb mix
local function handle_16n_cc(cc, raw, val)
  if cc >= 32 and cc <= 35 then
    cc_voice_drift(cc - 31, raw)
  elseif cc >= 36 and cc <= 39 then
    cc_voice_level(cc - 35, val)
  elseif cc == 46 then
    cc_master_speed(val)
  elseif cc == 47 then
    cc_reverb(val)
  end
end

-- Generic layout: fixed CC 1-8 block (drift first, then level)
--   CC 1-4: voice 1-4 drift
--   CC 5-8: voice 1-4 level
-- master speed + reverb live in params / encoders for generic controllers
local function handle_generic_cc(cc, raw, val)
  if cc >= 1 and cc <= 4 then
    cc_voice_drift(cc, raw)
  elseif cc >= 5 and cc <= 8 then
    cc_voice_level(cc - 4, val)
  end
end

function m_event(msg)
  if msg.type ~= "cc" then return end
  local cc  = msg.cc
  local raw = msg.val
  local val = raw / 127.0

  -- When a 16n is bound and auto-bind is enabled, use its layout.
  if is_16n and params:get("auto_bind_16n") == 1 then
    handle_16n_cc(cc, raw, val)
  else
    handle_generic_cc(cc, raw, val)
  end
end

m.event = m_event

-- -------------------------
-- ENCODERS
-- -------------------------

function enc(n, d)
  if n == 1 then
    current_voice = util.clamp(current_voice + d, 1, NUM_VOICES)

  elseif n == 2 then
    -- Selected voice speed (fine drift control)
    voices[current_voice].drift =
      util.clamp(voices[current_voice].drift + d * 0.001, -5.0, 4.0)
    if sample_loaded then send_voice_speed(current_voice) end

  elseif n == 3 then
    -- Selected voice level
    voices[current_voice].level =
      util.clamp(voices[current_voice].level + d * 0.02, 0.0, 1.0)
    if sample_loaded then send_voice_level(current_voice) end
  end
end

-- -------------------------
-- KEYS
-- -------------------------

function key(n, z)
  if z ~= 1 then return end

  if n == 2 then
    -- resync all
    if sample_loaded then
      for i = 1, NUM_VOICES do engine.seek(i, 0) end
    end

  elseif n == 3 then
    -- gate all on/off
    running = not running
    for i = 1, NUM_VOICES do gate_voice(i, running) end
  end
end

-- -------------------------
-- PARAMS
-- -------------------------

local function add_params()
  params:add_separator("POLYPHASE")

  params:add_file("sample", "sample")
  params:set_action("sample", function(path)
    if path ~= "" and path ~= nil then load_sample(path) end
  end)

  params:add_control("master_speed", "master speed",
    controlspec.new(0.25, 2.0, "lin", 0.01, 1.0, "x"))
  params:set_action("master_speed", function(v)
    master_speed = v
    if sample_loaded then send_all_speeds() end
  end)

  params:add_separator("CONTROL")

  params:add_option("auto_bind_16n", "auto bind 16n", {"yes", "no"}, 1)

  params:add_separator("GRAIN")

  params:add_control("grain_size", "grain size",
    controlspec.new(0.01, 0.5, "lin", 0.001, 0.1, "s"))
  params:set_action("grain_size", function(v)
    grain.size = v
    if sample_loaded then send_grain() end
  end)

  params:add_control("grain_density", "density",
    controlspec.new(1, 256, "lin", 1, 20, "hz"))
  params:set_action("grain_density", function(v)
    grain.density = v
    if sample_loaded then send_grain() end
  end)

  params:add_control("grain_jitter", "jitter",
    controlspec.new(0.0, 1.0, "lin", 0.01, 0.0, ""))
  params:set_action("grain_jitter", function(v)
    grain.jitter = v
    if sample_loaded then send_grain() end
  end)

  params:add_control("grain_spread", "spread",
    controlspec.new(0.0, 1.0, "lin", 0.01, 0.0, ""))
  params:set_action("grain_spread", function(v)
    grain.spread = v
    if sample_loaded then send_grain() end
  end)

  params:add_control("grain_pitch", "pitch",
    controlspec.new(-2.0, 2.0, "lin", 0.01, 1.0, ""))
  params:set_action("grain_pitch", function(v)
    grain.pitch = v
    if sample_loaded then send_grain() end
  end)

  params:add_separator("REVERB")

  params:add_control("reverb_mix", "reverb mix",
    controlspec.new(0.0, 1.0, "lin", 0.01, 0.2, ""))
  params:set_action("reverb_mix", function(v)
    reverb_mix = v
    if sample_loaded then engine.reverb_mix(v) end
  end)

  params:add_control("reverb_room", "reverb room",
    controlspec.new(0.0, 1.0, "lin", 0.01, 0.5, ""))
  params:set_action("reverb_room", function(v)
    if sample_loaded then engine.reverb_room(v) end
  end)

  params:add_control("reverb_damp", "reverb damp",
    controlspec.new(0.0, 1.0, "lin", 0.01, 0.5, ""))
  params:set_action("reverb_damp", function(v)
    if sample_loaded then engine.reverb_damp(v) end
  end)

  -- Per-voice drift
  for i = 1, NUM_VOICES do
    params:add_separator("VOICE " .. i)

    params:add_control("voice_" .. i .. "_drift", "drift",
      controlspec.new(-5.0, 4.0, "lin", 0.0001, (i-1)*0.002, ""))
    params:set_action("voice_" .. i .. "_drift", function(v)
      voices[i].drift = v
      if sample_loaded then send_voice_speed(i) end
    end)

    params:add_control("voice_" .. i .. "_level", "level",
      controlspec.new(0.0, 1.0, "lin", 0.01, 1.0, ""))
    params:set_action("voice_" .. i .. "_level", function(v)
      voices[i].level = v
      if sample_loaded then send_voice_level(i) end
    end)

    params:add_control("voice_" .. i .. "_pan", "pan",
      controlspec.new(-1.0, 1.0, "lin", 0.01, -0.6+(i-1)*0.4, ""))
    params:set_action("voice_" .. i .. "_pan", function(v)
      voices[i].pan = v
      if sample_loaded then engine.pan(i, v) end
    end)
  end
end

-- -------------------------
-- 16n DETECTION
-- -------------------------

-- Scan midi ports for a device named "16n". If found, reconnect the
-- midi handler to that specific port and flag it so the 16n CC layout
-- is used. Returns true if a 16n was found.
local function detect_16n()
  for i = 1, #midi.vports do
    local dev = midi.vports[i]
    local name = dev.name
    if name ~= nil and name ~= "none" then
      -- case-insensitive match on "16n"
      if string.find(string.lower(name), "16n") then
        m = midi.connect(i)
        m.event = m_event  -- reattach handler to the new connection
        is_16n = true
        print("polyphase: 16n detected on port " .. i .. " (" .. name .. ")")
        return true
      end
    end
  end
  return false
end

-- -------------------------
-- INIT
-- -------------------------

function init()
  if g and g.cols ~= nil then has_grid = true end

  add_params()
  params:read()
  params:bang()

  -- Detect a 16n faderbank and bind to it if present.
  -- Falls back silently to generic MIDI handling if none is found.
  detect_16n()
  if m and m.device ~= nil then has_midi = true end

  -- Poll each voice's phase position from the Glut engine
  phase_polls = {}
  for i = 1, NUM_VOICES do
    local p = poll.set("phase_" .. i)
    if p then
      p.callback = function(val)
        voices[i].phase = val % 1.0
      end
      p.time = 1/30
      p:start()
      phase_polls[i] = p
    end
  end

  metro.init(function()
    redraw()
    grid_redraw()
  end, 1/30):start()
end

function cleanup()
  if phase_polls then
    for i = 1, NUM_VOICES do
      if phase_polls[i] then phase_polls[i]:stop() end
    end
  end
end
