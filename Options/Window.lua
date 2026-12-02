-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

-- ClickGrid's own settings window: a title, an X, and nothing at the bottom. Ace3 draws the pages into it.
local _, ns = ...
local Window = {}
ns.Window = Window

local NAME = "ClickGridOptions"
local WIDTH, HEIGHT, MIN_WIDTH, MIN_HEIGHT = 720, 640, 560, 360
local SIDE, TOP, BOTTOM = 16, 40, 16

local frame

local function gui() return LibStub("AceGUI-3.0") end

local function fit()
  local container = Window.container
  container:SetWidth(frame:GetWidth() - 2 * SIDE)
  container:SetHeight(frame:GetHeight() - TOP - BOTTOM)
  container:DoLayout()
end

-- Draws the current settings. Ace3 redraws by itself after a change made in the window, but not after other changes.
function Window.refresh()
  if not frame or not frame:IsShown() then return end
  ns.Options.closeColorPicker()
  fit()
  LibStub("AceConfigDialog-3.0"):Open("ClickGrid", Window.container)
  fit()
end

local function create()
  frame = CreateFrame("Frame", NAME, UIParent, "BackdropTemplate")
  frame:SetSize(WIDTH, HEIGHT)
  frame:SetPoint("CENTER")
  -- The level Ace3 puts its own windows and widgets on.
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:SetResizable(true)
  if frame.SetResizeBounds then frame:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT)
  elseif frame.SetMinResize then frame:SetMinResize(MIN_WIDTH, MIN_HEIGHT) end
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true, tileSize = 32, edgeSize = 32, insets = { left = 8, right = 8, top = 8, bottom = 8 },
    })
  end

  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  frame.title:SetPoint("TOP", 0, -16)
  frame.title:SetText("ClickGrid")

  frame.close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  frame.close:SetPoint("TOPRIGHT", -4, -4)
  frame.close:SetScript("OnClick", function() Window.close() end)

  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -6, 6)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function()
    frame:StopMovingOrSizing()
    Window.refresh()
  end)

  Window.container = gui():Create("SimpleGroup")
  Window.container:SetLayout("Fill")
  Window.container:SetAutoAdjustHeight(false)
  Window.container.frame:SetParent(frame)
  Window.container.frame:SetFrameStrata("FULLSCREEN_DIALOG")
  Window.container.frame:ClearAllPoints()
  Window.container.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDE, -TOP)
  Window.container.frame:Show()

  frame:SetScript("OnSizeChanged", function() fit() end)
  -- Also runs when the whole interface comes back after being hidden.
  frame:SetScript("OnShow", function()
    Window.refresh()
    ns.Grid.applyVisibility()
  end)
  frame:SetScript("OnHide", function()
    ns.Grid.applyVisibility()
    ns.Options.closeColorPicker()
    gui():ClearFocus()
    Window.container:ReleaseChildren()
  end)
  -- Escape closes the windows named here.
  if UISpecialFrames then table.insert(UISpecialFrames, NAME) end
end

function Window.isOpen()
  return frame ~= nil and frame:IsShown()
end

function Window.open()
  if not frame then create() end
  frame:Show()
  Window.refresh()
  ns.Grid.applyVisibility()
end

function Window.close()
  if frame then frame:Hide() end
  ns.Grid.applyVisibility()
end
