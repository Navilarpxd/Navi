--[[
    🌸 Anti-AFK Cute 🌸
    - El personaje se mueve y salta cada 1 / 3 / 5 / 10 minutos
    - Botón "—" para minimizar a una burbuja 🌸 (toca la burbuja para volver)
    - Arrastrable (PC y móvil)
    - Si lo ejecutas otra vez, reemplaza al anterior (sin duplicados)
]]

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local VirtualUser = game:GetService("VirtualUser")

local player = Players.LocalPlayer

-- Sesión: si se ejecuta de nuevo, el bucle anterior se detiene
shared.CuteAntiAFK_Session = (shared.CuteAntiAFK_Session or 0) + 1
local session = shared.CuteAntiAFK_Session

-- Dónde poner la interfaz
local parentGui
pcall(function()
	parentGui = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not parentGui then
	parentGui = player:WaitForChild("PlayerGui")
end
local old = parentGui:FindFirstChild("CuteAntiAFK")
if old then old:Destroy() end

----------------------------------------------------------------
-- Colores
----------------------------------------------------------------
local C = {
	bg = Color3.fromRGB(255, 240, 246),
	title = Color3.fromRGB(255, 182, 213),
	text = Color3.fromRGB(110, 60, 90),
	btn = Color3.fromRGB(255, 214, 232),
	btnSel = Color3.fromRGB(255, 140, 190),
	on = Color3.fromRGB(150, 220, 175),
	off = Color3.fromRGB(240, 160, 160),
	stroke = Color3.fromRGB(255, 150, 195),
}

local function corner(obj, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = obj
end

local function stroke(obj, color, th)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = th or 2
	s.Parent = obj
end

local function label(parent, text, size, pos, textSize, bold)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.Size = size
	l.Position = pos
	l.TextColor3 = C.text
	l.TextSize = textSize or 14
	l.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
	l.Parent = parent
	return l
end

local function button(parent, text, size, pos, color)
	local b = Instance.new("TextButton")
	b.Text = text
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.TextColor3 = C.text
	b.TextSize = 14
	b.Font = Enum.Font.GothamBold
	b.AutoButtonColor = true
	b.Parent = parent
	corner(b, 10)
	return b
end

----------------------------------------------------------------
-- Interfaz
----------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "CuteAntiAFK"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = parentGui

local main = Instance.new("Frame")
main.Size = UDim2.new(0, 230, 0, 215)
main.Position = UDim2.new(0, 20, 0, 90)
main.BackgroundColor3 = C.bg
main.Parent = gui
corner(main, 16)
stroke(main, C.stroke, 2)

local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, 36)
titleBar.BackgroundColor3 = C.title
titleBar.Parent = main
corner(titleBar, 16)

-- tapa las esquinas inferiores redondeadas de la barra
local titleFix = Instance.new("Frame")
titleFix.Size = UDim2.new(1, 0, 0, 12)
titleFix.Position = UDim2.new(0, 0, 1, -12)
titleFix.BackgroundColor3 = C.title
titleFix.BorderSizePixel = 0
titleFix.Parent = titleBar

label(titleBar, "🌸 Anti-AFK", UDim2.new(1, -50, 1, 0), UDim2.new(0, 12, 0, 0), 16, true).TextXAlignment =
	Enum.TextXAlignment.Left

local minBtn = button(titleBar, "—", UDim2.new(0, 28, 0, 24), UDim2.new(1, -36, 0, 6), C.bg)
minBtn.ZIndex = 3

local status = label(main, "Activo ✨", UDim2.new(1, -20, 0, 20), UDim2.new(0, 10, 0, 44), 15, true)
local timerLbl = label(main, "Próximo movimiento: --:--", UDim2.new(1, -20, 0, 20), UDim2.new(0, 10, 0, 66), 13, false)

label(main, "Mover cada:", UDim2.new(1, -20, 0, 18), UDim2.new(0, 10, 0, 94), 13, false).TextXAlignment =
	Enum.TextXAlignment.Left

local row = Instance.new("Frame")
row.BackgroundTransparency = 1
row.Size = UDim2.new(1, -20, 0, 34)
row.Position = UDim2.new(0, 10, 0, 114)
row.Parent = main
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.Padding = UDim.new(0, 6)
layout.Parent = row

local toggleBtn = button(main, "ON 💚", UDim2.new(1, -20, 0, 30), UDim2.new(0, 10, 0, 156), C.on)
local nowBtn = button(main, "Mover ahora 🐾", UDim2.new(1, -20, 0, 20), UDim2.new(0, 10, 0, 190), C.btn)
nowBtn.TextSize = 12
main.Size = UDim2.new(0, 230, 0, 218)

-- Burbuja minimizada
local bubble = Instance.new("TextButton")
bubble.Size = UDim2.new(0, 46, 0, 46)
bubble.Position = main.Position
bubble.BackgroundColor3 = C.title
bubble.Text = "🌸"
bubble.TextSize = 24
bubble.AutoButtonColor = false
bubble.Visible = false
bubble.Parent = gui
corner(bubble, 23)
stroke(bubble, C.stroke, 2)

----------------------------------------------------------------
-- Lógica
----------------------------------------------------------------
local enabled = true
local interval = 5 * 60
local nextMove = os.clock() + interval
local conns = {}

local intervals = { 1, 3, 5, 10 }
local intervalBtns = {}

local function refreshButtons()
	for min, b in pairs(intervalBtns) do
		b.BackgroundColor3 = (min * 60 == interval) and C.btnSel or C.btn
	end
end

for _, min in ipairs(intervals) do
	local b = button(row, min .. "m", UDim2.new(0.25, -5, 1, 0), UDim2.new(0, 0, 0, 0), C.btn)
	intervalBtns[min] = b
	b.Activated:Connect(function()
		interval = min * 60
		nextMove = os.clock() + interval
		refreshButtons()
	end)
end
refreshButtons()

-- El movimiento del personaje
local function wiggle()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root) or hum.Health <= 0 then
		return
	end

	local origin = root.Position
	local angle = math.random() * math.pi * 2
	local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * math.random(5, 8)

	hum:MoveTo(origin + offset)
	hum.Jump = true
	task.wait(1.3)
	hum:MoveTo(origin)
	task.wait(1.3)

	-- extra: simula un clic por si acaso
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end

-- Evita el kick por inactividad de Roblox (20 min)
table.insert(conns, player.Idled:Connect(function()
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end))
end))

toggleBtn.Activated:Connect(function()
	enabled = not enabled
	if enabled then
		toggleBtn.Text = "ON 💚"
		toggleBtn.BackgroundColor3 = C.on
		status.Text = "Activo ✨"
		nextMove = os.clock() + interval
	else
		toggleBtn.Text = "OFF 💤"
		toggleBtn.BackgroundColor3 = C.off
		status.Text = "Pausado 💤"
		timerLbl.Text = "Próximo movimiento: --:--"
	end
end)

nowBtn.Activated:Connect(function()
	if enabled then
		task.spawn(wiggle)
		nextMove = os.clock() + interval
	end
end)

-- Bucle principal
task.spawn(function()
	while session == shared.CuteAntiAFK_Session and gui.Parent do
		if enabled then
			local remaining = nextMove - os.clock()
			if remaining <= 0 then
				wiggle()
				nextMove = os.clock() + interval
				remaining = interval
			end
			remaining = math.max(0, math.ceil(remaining))
			timerLbl.Text = string.format("Próximo movimiento: %02d:%02d", remaining // 60, remaining % 60)
		end
		task.wait(0.25)
	end
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
end)

----------------------------------------------------------------
-- Arrastrar + minimizar
----------------------------------------------------------------
local function makeDraggable(handle, target, onClick)
	local dragging, moved, dragStart, startPos = false, false, nil, nil

	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, moved = true, false
			dragStart = input.Position
			startPos = target.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					if not moved and onClick then
						onClick()
					end
				end
			end)
		end
	end)

	table.insert(conns, UIS.InputChanged:Connect(function(input)
		if
			dragging
			and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch)
		then
			local d = input.Position - dragStart
			if d.Magnitude > 6 then
				moved = true
			end
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end))
end

local function minimize()
	bubble.Position = main.Position
	main.Visible = false
	bubble.Visible = true
end

local function restore()
	main.Position = bubble.Position
	bubble.Visible = false
	main.Visible = true
end

makeDraggable(titleBar, main)
makeDraggable(bubble, bubble, restore)
minBtn.Activated:Connect(minimize)

-- Animación de entrada
main.BackgroundTransparency = 1
TweenService:Create(main, TweenInfo.new(0.4), { BackgroundTransparency = 0 }):Play()
