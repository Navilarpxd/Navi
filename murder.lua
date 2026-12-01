-- language: Lua, target: Roblox / Delta
-- ==========================================
-- NEXORA HUB BY NAVI (CUTECORE EDITION)
-- ==========================================
local players = game:GetService("Players")
local starterGui = game:GetService("StarterGui")
local coreGui = game:GetService("CoreGui")
local httpService = game:GetService("HttpService")
local marketplaceService = game:GetService("MarketplaceService")
local userInputService = game:GetService("UserInputService")
local tweenService = game:GetService("TweenService")
local workspaceService = game:GetService("Workspace")
local runService = game:GetService("RunService")
local replicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

-- IMÁGENES CUTECORE / ROSA ATUALIZADAS
local BACKGROUND_CUSTOM = "rbxassetid://108968333032754"
local BACKGROUND_LOADING = "rbxassetid://72345588725135"
local LOGO_PADRAO = "rbxassetid://100613688313812"

local ICON_INFO = "cherry"
local ICON_TROLL = "rbxassetid://13364900349"
local ICON_PLAYER = "fun"
local ICON_AVATAR = "user"
local ICON_RGB = "shield"
local ICON_MUSIC = "radio"
local ICON_TELEPORT = "map-pin"
local ICON_SKYBOX = "shield"
local ICON_CAR = "Car"
local ICON_HOUSE = "Home"
local ICON_PROTECAO = "shield"
local ICON_SCRIPTS = "computer"

getgenv().whscript = "Nexora HUB By Navi"
getgenv().ExecLogSecret = false

local BOT_TOKEN = ""
local CHANNEL_ID = "1558514534858366986"

local localPlayer = players.LocalPlayer or players.PlayerAdded:Wait()
local userId = localPlayer.UserId
local placeId = game.PlaceId
local v1 = (gethui and gethui()) or coreGui

local avatarUrl = "rbxthumb://type=Avatar&id=" .. player.UserId .. "&w=420&h=420"

local bgMusic = Instance.new("Sound")
bgMusic.SoundId = "rbxassetid://120474679999479"
bgMusic.Volume = 2
bgMusic.Looped = true
bgMusic.Parent = game:GetService("SoundService")
bgMusic:Play()

local loadingGui = Instance.new("ScreenGui")
loadingGui.Name = "NexoraHubLoading"
loadingGui.IgnoreGuiInset = true
loadingGui.ResetOnSpawn = false
loadingGui.DisplayOrder = 999999
loadingGui.Parent = v1

local bgImage = Instance.new("ImageLabel")
bgImage.Size = UDim2.new(1, 0, 1, 0)
bgImage.BackgroundColor3 = Color3.fromRGB(255, 182, 193) -- Rosa cutecore
bgImage.Image = BACKGROUND_LOADING
bgImage.ScaleType = Enum.ScaleType.Crop
bgImage.ZIndex = 1
bgImage.Parent = loadingGui

local darkOverlay = Instance.new("Frame")
darkOverlay.Size = UDim2.new(1, 0, 1, 0)
darkOverlay.BackgroundColor3 = Color3.fromRGB(255, 105, 180)
darkOverlay.BackgroundTransparency = 0.4
darkOverlay.ZIndex = 2
darkOverlay.Parent = loadingGui

local glowRing = Instance.new("Frame")
glowRing.Size = UDim2.new(0, 220, 0, 220)
glowRing.Position = UDim2.new(0.5, -110, 0.35, -110)
glowRing.BackgroundTransparency = 1
glowRing.ZIndex = 3
glowRing.Parent = loadingGui
Instance.new("UICorner", glowRing).CornerRadius = UDim.new(1, 0)
local ringStroke = Instance.new("UIStroke", glowRing)
ringStroke.Color = Color3.fromRGB(255, 192, 203)
ringStroke.Thickness = 5
ringStroke.Transparency = 0.1

local circleBg = Instance.new("Frame")
circleBg.Size = UDim2.new(0, 180, 0, 180)
circleBg.Position = UDim2.new(0.5, -90, 0.35, -90)
circleBg.BackgroundColor3 = Color3.fromRGB(255, 240, 245)
circleBg.ZIndex = 4
circleBg.Parent = loadingGui
Instance.new("UICorner", circleBg).CornerRadius = UDim.new(1, 0)

local logo = Instance.new("ImageLabel")
logo.Size = UDim2.new(0, 180, 0, 180)
logo.Position = UDim2.new(0.5, -90, 0.35, -90)
logo.BackgroundTransparency = 1
logo.Image = avatarUrl
logo.ScaleType = Enum.ScaleType.Fit 
logo.ZIndex = 5
logo.Parent = loadingGui
Instance.new("UICorner", logo).CornerRadius = UDim.new(1, 0)

local titleText = Instance.new("TextLabel")
titleText.Size = UDim2.new(1, 0, 0, 50)
titleText.Position = UDim2.new(0, 0, 0.58, 0)
titleText.BackgroundTransparency = 1
titleText.Text = "NEXORA HUB"
titleText.TextColor3 = Color3.fromRGB(255, 255, 255)
titleText.Font = Enum.Font.FredokaOne
titleText.TextSize = 40
titleText.TextStrokeTransparency = 0.3
titleText.ZIndex = 10
titleText.Parent = loadingGui

local subText = Instance.new("TextLabel")
subText.Size = UDim2.new(1, 0, 0, 30)
subText.Position = UDim2.new(0, 0, 0.64, 0)
subText.BackgroundTransparency = 1
subText.Text = "Bebe, " .. localPlayer.Name .. " <3"
subText.TextColor3 = Color3.fromRGB(255, 240, 245)
subText.Font = Enum.Font.GothamBold
subText.TextSize = 16
subText.ZIndex = 10
subText.Parent = loadingGui

local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(0.4, 0, 0, 10)
barBg.Position = UDim2.new(0.3, 0, 0.75, 0)
barBg.BackgroundColor3 = Color3.fromRGB(255, 182, 193)
barBg.ZIndex = 10
barBg.Parent = loadingGui
Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = Color3.fromRGB(255, 105, 180)
barFill.ZIndex = 11
barFill.Parent = barBg
Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

tweenService:Create(barFill, TweenInfo.new(5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.new(1, 0, 1, 0)}):Play()

task.delay(5, function()
    tweenService:Create(loadingGui, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Enabled = false}):Play()
    bgMusic:Stop()
    task.wait(1)
    loadingGui:Destroy()
    bgMusic:Destroy()
end)

local screen = Instance.new("Folder")
screen.Name = "screen"
screen.Parent = v1

-- CARREGAR A UI PRINCIPAL COM O PAINEL CORRIGIDO
task.spawn(function()
  local okWind, WindUI = pcall(function()
      return loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()
  end)
  
  if WindUI then
    pcall(function()
      local Window = WindUI:CreateWindow({
          Title = "Nexora HUB By Navi",
          Icon = "heart",
          Author = "by: samuel_mi244 & Navi",
          Folder = "NexoraHUB",
          Size = UDim2.fromOffset(580, 460),
          MinSize = Vector2.new(560, 350),
          MaxSize = Vector2.new(850, 560),
          Transparent = true,
          Theme = "Dark",
          Resizable = true,
          SideBarWidth = 200,
          HideSearchBar = true,
          ScrollBarEnabled = false,
          BackgroundImageTransparency = 0.3,
          Background = BACKGROUND_CUSTOM,
          User = { Enabled = true, Anonymous = false, Callback = function() end },
      })

      local listaAlvos = {}
      for _, p in ipairs(players:GetPlayers()) do
          table.insert(listaAlvos, p.Name)
      end

      local TargetName = ""

      -- ABAS FUNCIONAIS PREENCHIDAS
      local TabComandos = Window:Tab({ Title = "Comandos", Icon = "play", Locked = false })
      local SectionComandos = TabComandos:Section({ Title = "Oções de Jogador", Icon = "hammer", Opened = true })

      local DropdownCmds = SectionComandos:Dropdown({
          Title = "Selecionar Jogador",
          Values = listaAlvos,
          Value = "",
          Callback = function(opt) TargetName = opt end
      })

      local comandos = { "kick", "kill", "fling", "freeze", "unfreeze", "bring", "tp", "float", "jail", "unjail", "backrooms" }
      for _, cmd in ipairs(comandos) do
          SectionComandos:Button({
              Title = cmd:upper(),
              Desc = "Executar comando em " .. cmd,
              Callback = function()
                  if TargetName and TargetName ~= "" then
                      print("Executando: " .. cmd .. " em " .. TargetName)
                  end
              end
          })
      end

      local TabInfo = Window:Tab({ Title = "Info", Icon = ICON_INFO, Locked = false })
      TabInfo:Section({ Title = "Créditos" })
      TabInfo:Paragraph({ Title = "Nexora HUB By Navi", Content = "Feito com estilo cutecore para você!" })

    end)
  end
end)
