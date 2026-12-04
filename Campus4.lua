local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/chromatiks/evenesce/refs/heads/main/library.lua"))()
Library.MenuKeybind = Enum.KeyCode.P

local CONFIG_FOLDER = "Campus4"
local CONFIG_FILE = CONFIG_FOLDER .. "/config.json"
if isfolder and not isfolder(CONFIG_FOLDER) then pcall(makefolder, CONFIG_FOLDER) end

local function saveConfig()
	pcall(function()
		writefile(CONFIG_FILE, Library:GetConfig())
	end)
end

local function loadConfig()
	pcall(function()
		if isfile and isfile(CONFIG_FILE) then
			Library:LoadConfig(readfile(CONFIG_FILE))
		end
	end)
end

local KnownMinigames = {
	"Swim Spinner", "Telescope", "Study Hall", "Fairy Flight",
	"Computer", "Potionology", "Shopping", "English",
	"Archery", "Baton Swim", "Homework", "Basketball", "Goodnight", "Breakfast", "Card Match",
}

local ClassAliases = {
	["Student Store Rush"] = "Shopping",
	["Store Rush"] = "Shopping",
	["Computer Class"] = "Computer",
	["Computer Lab"] = "Computer",
	["Homework Chill"] = "Homework",
	["Homework Splash"] = "Homework",
	["Star Glazing"] = "Telescope",
	["Telescope Game"] = "Telescope",
	["Goodnight"] = "Goodnight",
	["Good Night"] = "Goodnight",
	["Bedtime"] = "Goodnight",
	["Sleep"] = "Goodnight",
	["Breakfast"] = "Breakfast",
	["Breakfast Fashion Show"] = "Breakfast",
	["Fashion Show"] = "Breakfast",
	["Cafeteria"] = "Breakfast",
	["Card Match"] = "Card Match",
	["Match Game"] = "Card Match",
	["Card Matching"] = "Card Match",
	["Match the Card"] = "Card Match",
}

local MinigameDetector = {}
MinigameDetector.__index = MinigameDetector

function MinigameDetector.new()
	local self = setmetatable({}, MinigameDetector)
	self.CurrentMinigame = nil
	self.CurrentClassName = nil
	self.Callbacks = {}
	self._polling = false
	self._connections = {}
	self._currentClassLabel = nil
	self._classZones = nil
	local rh4 = PlayerGui:FindFirstChild("RH4Classes")
	if rh4 then
		local ann = rh4:FindFirstChild("AnnouncementFrame")
		if ann then self._currentClassLabel = ann:FindFirstChild("CurrentClass") end
	end
	self:_startPolling()
	return self
end

function MinigameDetector:_startPolling()
	if self._polling then return end
	self._polling = true
	task.spawn(function()
		while self._polling do
			if self._currentClassLabel then
				local text = self._currentClassLabel.Text
				if text and text ~= "" and text ~= self.CurrentClassName then
					self:_onClassNameChanged(text)
				end
			end
			local classZones = workspace:FindFirstChild("ClassTeleportBricks")
			if classZones then
				local zones = classZones:FindFirstChild("ClassZones")
				if zones then self._classZones = zones end
			end
			task.wait(1)
		end
	end)
end

function MinigameDetector:_onClassNameChanged(text)
	if not text or text == "" then
		self:_setMinigame(nil)
		return
	end
	self.CurrentClassName = text
	self:_setMinigame(self:_matchMinigame(text))
end

function MinigameDetector:_matchMinigame(text)
	if not text then return nil end
	local lower = string.lower(text)
	for _, name in ipairs(KnownMinigames) do
		if string.lower(name) == lower then return name end
	end
	for _, name in ipairs(KnownMinigames) do
		if string.find(lower, string.lower(name), 1, true) then return name end
	end
	for alias, handlerName in pairs(ClassAliases) do
		if string.find(lower, string.lower(alias), 1, true) then return handlerName end
	end
	return text
end

function MinigameDetector:_setMinigame(name)
	if self.CurrentMinigame == name then return end
	local previous = self.CurrentMinigame
	self.CurrentMinigame = name
	for _, cb in ipairs(self.Callbacks) do
		task.spawn(cb, name, previous)
	end
end

function MinigameDetector:OnMinigameChanged(callback)
	table.insert(self.Callbacks, callback)
end

function MinigameDetector:GetCurrentMinigame()
	return self.CurrentMinigame
end

function MinigameDetector:Destroy()
	self._polling = false
	for _, conn in ipairs(self._connections) do conn:Disconnect() end
	table.clear(self._connections)
	table.clear(self.Callbacks)
end

local MinigameHandler = {}
MinigameHandler.__index = MinigameHandler

function MinigameHandler.new(detector)
	local self = setmetatable({}, MinigameHandler)
	self.Detector = detector
	self.Handlers = {}
	self.ActiveHandler = nil
	self.Enabled = {}
	return self
end

function MinigameHandler:Register(exactName, handler)
	self.Handlers[exactName] = handler
	self.Enabled[exactName] = false
end

function MinigameHandler:SetEnabled(exactName, enabled)
	self.Enabled[exactName] = enabled
	if not enabled and self.ActiveHandler and self.ActiveHandler.name == exactName then
		self:_stopCurrent()
	end
	if enabled and self.Handlers[exactName] then
		local current = self.Detector:GetCurrentMinigame()
		if current == exactName then
			self:_startHandler(exactName)
		end
	end
end

function MinigameHandler:Start()
	self.Detector:OnMinigameChanged(function(current, previous)
		if previous and self.ActiveHandler then self:_stopCurrent() end
		if current and self.Enabled[current] and self.Handlers[current] then
			self:_startHandler(current)
		end
	end)
end

function MinigameHandler:_startHandler(name)
	local h = self.Handlers[name]
	if not h then return end
	if self.ActiveHandler then self:_stopCurrent() end
	self.ActiveHandler = { name = name, handler = h }
	if h.Start then task.spawn(function() h:Start(self.Detector) end) end
end

function MinigameHandler:_stopCurrent()
	if not self.ActiveHandler then return end
	local h = self.ActiveHandler.handler
	if h and h.Stop then task.spawn(function() h:Stop() end) end
	self.ActiveHandler = nil
end

local SwimSpinner = {}
SwimSpinner.__index = SwimSpinner

function SwimSpinner.new()
	local self = setmetatable({}, SwimSpinner)
	self.Running = false
	return self
end

function SwimSpinner:Start(detector)
	self.Running = true
	self:_destroyPadding()
end

function SwimSpinner:_destroyPadding()
	local ok, nils = pcall(getnilinstances)
	if ok and nils then
		for _, obj in pairs(nils) do
			if obj:IsA("MeshPart") and (obj.Name == "Padding1" or obj.Name == "Padding2" or obj.Name == "Padding" or obj.Name == "Padding3" or obj.Name == "Padding4") then
				pcall(function() obj:Destroy() end)
			end
		end
	end
	local paths = {
		{"JumpingPoolMinigame", "Spinner", "Arm1", "Padding1"},
		{"JumpingPoolMinigame", "Spinner", "Arm1", "Padding2"},
		{"JumpingPoolMinigame", "Spinner", "Arm2", "Padding3"},
		{"JumpingPoolMinigame", "Spinner", "Arm2", "Padding4"},
	}
	for _, path in ipairs(paths) do
		local obj = workspace
		for _, name in ipairs(path) do
			obj = obj:FindFirstChild(name)
			if not obj then break end
		end
		if obj then pcall(function() obj:Destroy() end) end
	end
	for _, obj in pairs(workspace:GetDescendants()) do
		if not obj:IsA("BasePart") then continue end
		if obj.Name == "Padding1" or obj.Name == "Padding2" or obj.Name == "Padding3" or obj.Name == "Padding4" or obj.Name == "Padding" then
			pcall(function() obj:Destroy() end)
		end
	end
end

function SwimSpinner:Stop()
	self.Running = false
end

local StarGlazing = {}
StarGlazing.__index = StarGlazing

function StarGlazing.new()
	local self = setmetatable({}, StarGlazing)
	self.Running = false
	self._connections = {}
	self._remote = nil
	self._inGame = false
	self._clickedStars = {}
	return self
end

function StarGlazing:Start(detector)
	self.Running = true
	self._remote = ReplicatedStorage:FindFirstChild("TelescopeGameRemote")
	if not self._remote then
		self._remote = ReplicatedStorage:WaitForChild("TelescopeGameRemote", 10)
	end

	if self._remote then
		local conn = self._remote.OnClientEvent:Connect(function(action, data)
			if not self.Running then return end
			if action == "Spawn" and data then
				task.wait(0.05)
				pcall(function() self._remote:FireServer("Get", data) end)
			elseif action == "Start" then
				self._inGame = true
				table.clear(self._clickedStars)
			elseif action == "Results" or action == "End" then
				self._inGame = false
				if self.Running then
					task.wait(3)
					if self.Running then self:_enterTelescope() end
				end
			end
		end)
		table.insert(self._connections, conn)
	end

	task.spawn(function()
		task.wait(1)
		if self.Running then self:_enterTelescope() end
	end)

	task.spawn(function()
		while self.Running do
			self:_clickStars()
			task.wait(0.1)
		end
	end)
end

function StarGlazing:_findTelescope()
	local function searchIn(parent)
		for _, child in pairs(parent:GetDescendants()) do
			if child:IsA("BasePart") then
				local prox = child:FindFirstChildOfClass("ProximityPrompt")
				if prox then return child, prox end
			end
			if child:IsA("Model") then
				local prox = child:FindFirstChildOfClass("ProximityPrompt")
				if prox then
					local part = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
					if part then return part, prox end
				end
			end
		end
		return nil, nil
	end

	local tm = workspace:FindFirstChild("TelescopeMinigame")
	if tm then
		local p, pr = searchIn(tm)
		if p then return p, pr end
	end

	for _, child in pairs(workspace:GetDescendants()) do
		local name = string.lower(child.Name)
		if string.find(name, "telescope") then
			if child:IsA("BasePart") then
				local prox = child:FindFirstChildOfClass("ProximityPrompt")
				if prox then return child, prox end
			elseif child:IsA("Model") then
				local prox = child:FindFirstChildOfClass("ProximityPrompt")
				if not prox then
					for _, d in pairs(child:GetDescendants()) do
						if d:IsA("ProximityPrompt") then prox = d break end
					end
				end
				if prox then
					local part = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
					if part then return part, prox end
				end
				local part = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
				if part then return part, nil end
			end
		end
	end
	return nil, nil
end

function StarGlazing:_enterTelescope()
	if not self.Running then return end
	local part, prox = self:_findTelescope()
	if not part then return end

	local char = LocalPlayer.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	hrp.CFrame = part.CFrame * CFrame.new(0, 0, -3)
	task.wait(0.5)

	if prox then
		pcall(function() fireproximityprompt(prox) end)
		task.wait(0.5)
	end

	local cd = part:FindFirstChildOfClass("ClickDetector")
	if cd then
		pcall(function() fireclickdetector(cd) end)
		task.wait(0.5)
	end

	pcall(function() firetouchinterest(hrp, part, 0) end)
	task.wait(0.05)
	pcall(function() firetouchinterest(hrp, part, 1) end)
	task.wait(0.5)

	if prox then
		pcall(function() fireproximityprompt(prox) end)
		task.wait(0.5)
	end

	task.wait(1)
	if self._remote and not self._inGame and self.Running then
		pcall(function() self._remote:FireServer("Start") end)
	end
end

function StarGlazing:_getTelescopeGui()
	for _, g in pairs(PlayerGui:GetChildren()) do
		if not g:IsA("ScreenGui") or not g.Enabled then continue end
		local name = string.lower(g.Name)
		if string.find(name, "telescope") or string.find(name, "star") or string.find(name, "glaz") or string.find(name, "sky") then
			return g
		end
	end
	for _, g in pairs(PlayerGui:GetChildren()) do
		if not g:IsA("ScreenGui") or not g.Enabled then continue end
		local hasStarBtn = false
		for _, desc in pairs(g:GetDescendants()) do
			if desc:IsA("ImageButton") and desc.Visible and desc.Image ~= "" then
				hasStarBtn = true
				break
			end
		end
		if hasStarBtn then
			local name = string.lower(g.Name)
			if name ~= "chat" and name ~= "topbar" and name ~= "backpack" and not string.find(name, "rh4class") then
				local btnCount = 0
				for _, desc in pairs(g:GetDescendants()) do
					if desc:IsA("ImageButton") and desc.Visible then btnCount += 1 end
				end
				if btnCount >= 2 then return g end
			end
		end
	end
	return nil
end

function StarGlazing:_clickStars()
	local gui = self:_getTelescopeGui()
	if not gui then return end

	for _, desc in pairs(gui:GetDescendants()) do
		if not self.Running then return end
		if desc:IsA("ImageButton") and desc.Visible and desc.ImageTransparency < 0.5 then
			local id = tostring(desc)
			if not self._clickedStars[id] then
				self._clickedStars[id] = true
				pcall(function() firesignal(desc.MouseButton1Click) end)
			end
		end
		if desc:IsA("TextButton") and desc.Visible then
			local name = string.lower(desc.Name)
			local txt = string.lower(desc.Text)
			if string.find(name, "star") or string.find(name, "shoot") or string.find(name, "bright")
				or string.find(txt, "star") or string.find(txt, "shoot") or string.find(txt, "bright") then
				pcall(function() firesignal(desc.MouseButton1Click) end)
			end
		end
	end

	table.clear(self._clickedStars)
end

function StarGlazing:Stop()
	self.Running = false
	self._inGame = false
	for _, conn in ipairs(self._connections) do conn:Disconnect() end
	table.clear(self._connections)
	if self._remote then
		pcall(function() self._remote:FireServer("End") end)
	end
	self._remote = nil
	table.clear(self._clickedStars)
end

local SymbolsByColor = {
	{ name = "Backpack", r = 255, g = 88, b = 205 },
	{ name = "Unisus", r = 130, g = 92, b = 255 },
	{ name = "Pen", r = 36, g = 186, b = 241 },
	{ name = "Flower", r = 71, g = 198, b = 71 },
	{ name = "Puppy", r = 236, g = 177, b = 59 },
}

local StudyHall = {}
StudyHall.__index = StudyHall

function StudyHall.new()
	local self = setmetatable({}, StudyHall)
	self.Running = false
	return self
end

function StudyHall:Start(detector)
	self.Running = true
	task.spawn(function()
		while self.Running do
			self:_doRound()
			task.wait(0.5)
		end
	end)
end

function StudyHall:_getFrame()
	local rh4 = PlayerGui:FindFirstChild("RH4Classes")
	if not rh4 then return nil end
	local sh = rh4:FindFirstChild("StudyHallCramSession")
	if not sh then return nil end
	return sh
end

function StudyHall:_doRound()
	local sh = self:_getFrame()
	if not sh then return end
	if not sh.Visible then return end
	local studying = sh:FindFirstChild("Studying")
	local answering = sh:FindFirstChild("AnswerTime")
	if not studying or not answering then return end
	if studying.Visible then
		local sequence = self:_readSequence(studying)
		if #sequence == 0 then return end
		local readyBtn = studying:FindFirstChild("Ready")
		if readyBtn then
			local btn = readyBtn:FindFirstChild("Button")
			if btn then
				self:_fireClick(btn)
				task.wait(0.3)
			end
		end
		if not self.Running then return end
		for _, symbolName in ipairs(sequence) do
			if not self.Running then return end
			self:_clickSymbol(answering, symbolName)
			task.wait(0.15)
		end
		local lastSymbol = sequence[#sequence]
		if not lastSymbol then return end
		for _attempt = 1, 20 do
			if not self.Running then return end
			local sh = self:_getFrame()
			if not sh or not sh.Visible then break end
			local ans = sh:FindFirstChild("AnswerTime")
			if not ans then break end
			local resetFrame = ans:FindFirstChild("Reset")
			if not resetFrame then break end
			local resetBtn = resetFrame:FindFirstChild("Button")
			if not resetBtn then break end
			self:_fireClick(resetBtn)
			task.wait(0.1)
			if not self.Running then return end
			self:_clickSymbol(ans, lastSymbol)
			task.wait(0.1)
		end
	end
end

function StudyHall:_readSequence(studyingFrame)
	local cards = studyingFrame:FindFirstChild("FlashcardsToMemorize")
	if not cards then return {} end
	local sequence = {}
	for i = 1, 8 do
		local card = cards:FindFirstChild(tostring(i))
		if not card or not card.Visible then break end
		local icon = card:FindFirstChild("Icon")
		if not icon then break end
		local matched = self:_matchColor(icon.ImageColor3)
		if matched then
			table.insert(sequence, matched)
		else
			break
		end
	end
	return sequence
end

function StudyHall:_matchColor(color)
	local bestDist = math.huge
	local bestName = nil
	for _, sym in ipairs(SymbolsByColor) do
		local dr = color.R * 255 - sym.r
		local dg = color.G * 255 - sym.g
		local db = color.B * 255 - sym.b
		local dist = dr * dr + dg * dg + db * db
		if dist < bestDist then
			bestDist = dist
			bestName = sym.name
		end
	end
	if bestDist < 2000 then return bestName end
	return nil
end

function StudyHall:_clickSymbol(answering, symbolName)
	local buttons = answering:FindFirstChild("Buttons")
	if not buttons then return end
	local symBtn = buttons:FindFirstChild(symbolName)
	if not symBtn then return end
	local bg = symBtn:FindFirstChild("BG")
	if not bg then return end
	local modeBtn = bg:FindFirstChild("ModeButton")
	if not modeBtn then return end
	local clickBtn = modeBtn:FindFirstChild("Button")
	if not clickBtn then return end
	self:_fireClick(clickBtn)
end

function StudyHall:_fireClick(btn)
	if btn:IsA("TextButton") or btn:IsA("ImageButton") then
		local ok, _ = pcall(function() firesignal(btn.MouseButton1Click) end)
		if not ok then pcall(function() btn.MouseButton1Click:Fire() end) end
	end
end

function StudyHall:Stop()
	self.Running = false
end

local CardMatch = {}
CardMatch.__index = CardMatch

function CardMatch.new()
	local self = setmetatable({}, CardMatch)
	self.Running = false
	return self
end

function CardMatch:Start(detector)
	self.Running = true
	task.spawn(function()
		while self.Running do
			self:_doMatch()
			task.wait(0.3)
		end
	end)
end

function CardMatch:_findMatchGui()
	for _, gui in pairs(PlayerGui:GetChildren()) do
		if not gui:IsA("ScreenGui") or not gui.Enabled then continue end
		for _, desc in pairs(gui:GetDescendants()) do
			if desc:IsA("TextLabel") and desc:IsA("GuiObject") and desc.Visible then
				local txt = string.lower(desc.Text)
				if string.find(txt, "match") and string.find(txt, "card") then
					return gui
				end
			end
		end
	end
	for _, gui in pairs(PlayerGui:GetChildren()) do
		if not gui:IsA("ScreenGui") or not gui.Enabled then continue end
		local name = string.lower(gui.Name)
		if string.find(name, "card") or string.find(name, "match") then
			return gui
		end
	end
	return nil
end

function CardMatch:_getImage(el)
	if (el:IsA("ImageLabel") or el:IsA("ImageButton")) and el.Image ~= "" then return el.Image end
	for _, child in pairs(el:GetChildren()) do
		if (child:IsA("ImageLabel") or child:IsA("ImageButton")) and child.Image ~= "" then
			return child.Image
		end
	end
	for _, child in pairs(el:GetDescendants()) do
		if (child:IsA("ImageLabel") or child:IsA("ImageButton")) and child.Image ~= "" then
			return child.Image
		end
	end
	return nil
end

function CardMatch:_doMatch()
	local gui = self:_findMatchGui()
	if not gui then return end

	local allImages = {}
	for _, desc in pairs(gui:GetDescendants()) do
		if (desc:IsA("ImageLabel") or desc:IsA("ImageButton")) and desc.Visible and desc.Image ~= "" then
			table.insert(allImages, desc)
		end
	end
	if #allImages == 0 then return end

	table.sort(allImages, function(a, b)
		return a.AbsolutePosition.Y < b.AbsolutePosition.Y
	end)

	local topY = allImages[1].AbsolutePosition.Y
	local targetCandidates = {}
	local gridCandidates = {}

	for _, img in ipairs(allImages) do
		if img.AbsolutePosition.Y < topY + 150 then
			table.insert(targetCandidates, img)
		else
			table.insert(gridCandidates, img)
		end
	end

	if #targetCandidates == 0 then return end

	table.sort(targetCandidates, function(a, b)
		return a.AbsoluteSize.X * a.AbsoluteSize.Y > b.AbsoluteSize.X * b.AbsoluteSize.Y
	end)
	local targetImage = targetCandidates[1].Image

	local gridButtons = {}
	for _, img in ipairs(gridCandidates) do
		local btn = nil
		local p = img
		while p and p ~= gui do
			if p:IsA("ImageButton") or p:IsA("TextButton") then
				btn = p
				break
			end
			p = p.Parent
		end
		if btn then
			local found = false
			for _, existing in pairs(gridButtons) do
				if existing.btn == btn then found = true break end
			end
			if not found then
				table.insert(gridButtons, { btn = btn, image = img.Image })
			end
		elseif img:IsA("ImageButton") then
			table.insert(gridButtons, { btn = img, image = img.Image })
		end
	end

	if #gridButtons == 0 then
		for _, desc in pairs(gui:GetDescendants()) do
			if (desc:IsA("ImageButton") or desc:IsA("TextButton")) and desc.Visible then
				if desc.AbsolutePosition.Y > topY + 150 then
					local image = self:_getImage(desc)
					table.insert(gridButtons, { btn = desc, image = image })
				end
			end
		end
	end

	if #gridButtons == 0 then return end

	for _, entry in ipairs(gridButtons) do
		if entry.image == targetImage then
			pcall(function() firesignal(entry.btn.MouseButton1Click) end)
			task.wait(0.5)
			return
		end
	end

	for _, entry in ipairs(gridButtons) do
		for _, child in pairs(entry.btn:GetDescendants()) do
			if (child:IsA("ImageLabel") or child:IsA("ImageButton")) and child.Image == targetImage then
				pcall(function() firesignal(entry.btn.MouseButton1Click) end)
				task.wait(0.5)
				return
			end
		end
	end

	if #gridButtons > 0 then
		local entry = gridButtons[math.random(1, #gridButtons)]
		pcall(function() firesignal(entry.btn.MouseButton1Click) end)
		task.wait(0.5)
	end
end

function CardMatch:Stop()
	self.Running = false
end

local ComputerGame = {}
ComputerGame.__index = ComputerGame

function ComputerGame.new()
	local self = setmetatable({}, ComputerGame)
	self.Running = false
	self._connections = {}
	self._currentWord = nil
	self._remote = nil
	self._typing = false
	self._seated = false
	return self
end

function ComputerGame:Start(detector)
	self.Running = true
	self._typing = false
	self._seated = false
	task.spawn(function()
		while self.Running do
			self._remote = ReplicatedStorage:FindFirstChild("ComputerMinigameRemotes")
			if self._remote then break end
			task.wait(1)
		end
		if not self.Running or not self._remote then return end

		local updateRemote = self._remote:FindFirstChild("Update")
		if updateRemote then
			local conn = updateRemote.OnClientEvent:Connect(function(data)
				if not self.Running then return end
				if data and data.CurrentWord then
					if data.CurrentWord == self._currentWord then return end
					self._currentWord = data.CurrentWord
					if not self._seated then
						self:_sitOnChair()
					end
					self:_typeWord(data.CurrentWord)
				end
			end)
			table.insert(self._connections, conn)
		end

		local toggleRemote = self._remote:FindFirstChild("ToggleGameState")
		if toggleRemote then
			local conn = toggleRemote.OnClientEvent:Connect(function(visible)
				if not self.Running then return end
				if not visible then
					self._typing = false
					self._currentWord = nil
				end
			end)
			table.insert(self._connections, conn)
		end

		if not self._seated then
			self:_sitOnChair()
		end

		while self.Running do
			local gui = PlayerGui:FindFirstChild("ComputerMinigame")
			if gui then
				local wordLabel = gui:FindFirstChild("CurrentWord", true)
				if wordLabel and wordLabel:IsA("TextLabel") and wordLabel.Text ~= "" then
					local w = wordLabel.Text
					if w ~= self._currentWord then
						self._currentWord = w
						self:_typeWord(w)
					end
				end
			end
			task.wait(0.5)
		end
	end)
end

function ComputerGame:_sitOnChair()
	task.spawn(function()
		task.wait(3)
		local char = LocalPlayer.Character
		if not char then return end
		local root = char:FindFirstChild("HumanoidRootPart")
		if not root then return end
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		if not humanoid then return end
		if humanoid.Sit then
			self._seated = true
			return
		end

		local seat = nil
		local cc = workspace:FindFirstChild("ComputerClass")
		if not cc then
			for _ = 1, 10 do
				task.wait(1)
				cc = workspace:FindFirstChild("ComputerClass")
				if cc then break end
			end
		end

		if cc then
			local chairs = cc:FindFirstChild("ComputerChairs")
			if chairs then
				for _, child in pairs(chairs:GetDescendants()) do
					if (child:IsA("Seat") or child:IsA("VehicleSeat")) and not child.Occupant then
						seat = child
						break
					end
				end
			end
			if not seat then
				for _, child in pairs(cc:GetDescendants()) do
					if (child:IsA("Seat") or child:IsA("VehicleSeat")) and not child.Occupant then
						seat = child
						break
					end
				end
			end
		end

		if not seat then
			for _, obj in pairs(workspace:GetDescendants()) do
				if (obj:IsA("Seat") or obj:IsA("VehicleSeat")) and not obj.Occupant then
					local name = string.lower(obj:GetFullName())
					if string.find(name, "computer") then
						seat = obj
						break
					end
				end
			end
		end

		if not seat then return end
		root.CFrame = seat.CFrame + Vector3.new(0, 2, 0)
		task.wait(0.5)
		if seat:IsA("Seat") or seat:IsA("VehicleSeat") then
			seat:Sit(humanoid)
		end
		local pp = seat:FindFirstChildOfClass("ProximityPrompt")
		if pp then pcall(function() fireproximityprompt(pp) end) end
		self._seated = true
	end)
end

function ComputerGame:_typeWord(word)
	if self._typing then return end
	self._typing = true
	task.spawn(function()
		if not self._remote then self._typing = false return end
		local letterRemote = self._remote:FindFirstChild("LetterTyped")
		if not letterRemote then self._typing = false return end

		for i = 1, string.len(word) do
			if not self.Running then break end
			if self._currentWord ~= word then break end
			local c = string.sub(word, i, i)
			if c == " " then continue end
			pcall(function() letterRemote:FireServer(c) end)
			task.wait(0.05)
		end
		self._typing = false
		task.wait(0.1)
		if self.Running and self._currentWord and self._currentWord ~= word then
			self:_typeWord(self._currentWord)
		end
	end)
end

function ComputerGame:Stop()
	self.Running = false
	self._typing = false
	self._seated = false
	for _, conn in ipairs(self._connections) do conn:Disconnect() end
	table.clear(self._connections)
	self._remote = nil
	self._currentWord = nil
end

local Potionology = {}
Potionology.__index = Potionology

local PotionImages = {
	"rbxassetid://8972758809",
	"rbxassetid://8972759801",
	"rbxassetid://8972759468",
	"rbxassetid://8972760388",
}

function Potionology.new()
	local self = setmetatable({}, Potionology)
	self.Running = false
	self._connections = {}
	self._sequence = {}
	self._roundId = 0
	return self
end

function Potionology:Start(detector)
	self.Running = true
	local remote = ReplicatedStorage:FindFirstChild("PotionologyClassRemote")
	if not remote then
		remote = ReplicatedStorage:WaitForChild("PotionologyClassRemote", 10)
	end
	if not remote then return end
	self._remote = remote

	local conn = remote.OnClientEvent:Connect(function(action, data)
		if not self.Running then return end
		if action == "StartRound" and data then
			self._roundId = self._roundId + 1
			self._sequence = data
			self:_playRound(self._roundId)
		end
	end)
	table.insert(self._connections, conn)
end

function Potionology:_getRecipeImage()
	local gui = PlayerGui:FindFirstChild("RH4Classes")
	if not gui then return nil end
	local pg = gui:FindFirstChild("PotionologyGame")
	if not pg then return nil end
	local recipe = pg:FindFirstChild("recipe")
	if not recipe then return nil end
	local btn1 = recipe:FindFirstChild("Button1")
	if not btn1 then return nil end
	return btn1.Image
end

function Potionology:_playRound(roundId)
	task.spawn(function()
		task.wait(0.5)
		if roundId ~= self._roundId then return end
		local gui = PlayerGui:FindFirstChild("RH4Classes")
		if not gui then return end
		local pg = gui:FindFirstChild("PotionologyGame")
		if not pg then return end
		local buttons = pg:FindFirstChild("buttons")
		if not buttons then return end

		local seq = self._sequence
		for i, potionIndex in ipairs(seq) do
			if not self.Running then return end
			if roundId ~= self._roundId then return end
			local targetImage = PotionImages[potionIndex]
			if not targetImage then continue end

			local recipeImg = self:_getRecipeImage()
			if recipeImg and recipeImg ~= targetImage then
				targetImage = recipeImg
			end

			for _, btn in pairs(buttons:GetChildren()) do
				if btn:IsA("ImageButton") and btn.Image == targetImage then
					pcall(function() firesignal(btn.MouseButton1Click) end)
					break
				end
			end

			for waitTick = 1, 10 do
				task.wait(0.1)
				local nextImg = self:_getRecipeImage()
				if not nextImg or nextImg ~= targetImage then break end
			end
		end
	end)
end

function Potionology:Stop()
	self.Running = false
	self._roundId = self._roundId + 1
	for _, conn in ipairs(self._connections) do conn:Disconnect() end
	table.clear(self._connections)
	self._sequence = {}
end

local FairyFlight = {}
FairyFlight.__index = FairyFlight

function FairyFlight.new()
	local self = setmetatable({}, FairyFlight)
	self.Running = false
	self._visited = {}
	return self
end

function FairyFlight:Start(detector)
	self.Running = true
	self._visited = {}
	task.spawn(function()
		task.wait(1)
		while self.Running do
			self:_collectRings()
			task.wait(0.3)
		end
	end)
end

function FairyFlight:_getRoot()
	local char = LocalPlayer.Character
	if not char then return nil end
	return char:FindFirstChild("HumanoidRootPart")
end

function FairyFlight:_collectRings()
	local root = self:_getRoot()
	if not root then return end
	local model = workspace:FindFirstChild("FlightClassModel")
	if not model then return end
	local container = model:FindFirstChild("FlightClassRings")
	if not container then return end

	local rings = {}
	for _, folder in pairs(container:GetChildren()) do
		if self._visited[folder] then continue end
		local ring = folder:FindFirstChild("1")
		if ring and ring:IsA("BasePart") then
			table.insert(rings, { part = ring, folder = folder })
		end
	end

	if #rings == 0 then
		self._visited = {}
		return
	end

	local closest = nil
	local closestDist = math.huge
	for _, r in ipairs(rings) do
		local dist = (r.part.Position - root.Position).Magnitude
		if dist < closestDist then
			closestDist = dist
			closest = r
		end
	end
	if not closest then return end
	self._visited[closest.folder] = true
	root.CFrame = closest.part.CFrame
	task.wait(0.1)
	pcall(function() firetouchinterest(root, closest.part, 0) end)
	task.wait(0.05)
	pcall(function() firetouchinterest(root, closest.part, 1) end)
end

function FairyFlight:Stop()
	self.Running = false
	self._visited = {}
end

local EnglishAnswers = {
	["It was an _______ mistake."] = "Amateur",
	["I'm going to win this ________!"] = "Argument",
	["I'm going to study in the _______."] = "Library",
	["Valentines day is on ________ 14th."] = "February",
	["I didn't give up ______ I learned how to spell the word."] = "Until",
	["A good host knows how to ___________ their guests."] = "Accommodate",
	["It was so ____________."] = "Embarrassing",
	["I wanted another piece of cake, because I love _______."] = "Dessert",
	["I accidently bit my ______."] = "Tongue",
	["That is ______ being crazy for one day."] = "Enough",
	["_________ comes after Tuesday."] = "Wednesday",
	["The sky is _________ today."] = "Beautiful",
	["We'll have to wait _____ tomorrow."] = "Until",
	["The chameleon went into __________ to protect itself."] = "Camouflage",
	["I had drank ____ of soda at the party."] = "a lot",
	["It's _________ that my kitten loves to chase her own tail."] = "Apparent",
	["The ___________ is everything around us, like the air, trees, and animals."] = "Environment",
	["The _______ of noise in the early morning was calming, as if the world was taking a deep, peaceful breath."] = "Absence",
	["I was _________ finished with my homework when my dog jumped on the desk and knocked everything over!"] = "Basically",
	["She is __________ the happiest when she's surrounded by her friends and family."] = "Definitely",
	["We're going to the beach ________."] = "Tomorrow",
	["I marked the entire month on my ________ with smiley faces, because every day feels like a fun new adventure!"] = "Calendar",
	["The _________ in her eyes was contagious, inspiring everyone around her."] = "Curiosity",
	["The fairy flew into the room wearing a _________ sparkling dress."] = "Glamorous",
	["I'm so ________ for my friends who always make me laugh."] = "Grateful",
	["I still can't believe what ________ when the puppy found the pile of pillows and decided it was his new bed!"] = "Happened",
	["They got an ________ medal for being a good helper."] = "Honorary",
	["The two puppies are _______ in size and color."] = "Similar",
	["The artist's _____ painting made everyone smile because it was so unique and fun."] = "Weird",
	["It took her by ________."] = "Surprise",
	["They had a __________ shopping trip."] = "Successful",
	["Oracas are very ___________ animals."] = "Intelligent",
	["I got my drivers _______ today!"] = "License",
	["An interesting thought ________ to her."] = "Occurred",
	["His ________ joke made everyone giggle."] = "Humorous",
	["The students left the room __________ after the bell rang."] = "Immediately",
	["Please don't _________ during the movie."] = "Interrupt",
	["The nature fairy has a lot of _________ about animals."] = "Knowledge",
	["The __________ lit up the sky during the storm."] = "Lightning",
	["Her bright pink dress was very __________ at the party."] = "Noticeable",
	["We celebrated the special ________ with a big party."] = "Occasion",
	["Her __________ efforts finally paid off when she won the race."] = "Persistent",
	["He gave me a _____ of pie."] = "Piece",
	["Always ________ to finish all of your school work."] = "Remember",
	["She will _______ many gifts for her birthday."] = "Receive",
	["Ice fairies show great __________ to the cold weather."] = "Resistance",
	["We need to ________ the recycling from the trash."] = "Separate",
	["He has a ________ to be late for class."] = "Tendency",
	["We wanted to go to the park, but ____________, it started raining."] = "Unfortunately",
	["Her explanation finally made _____ to me."] = "Sense",
	["The dog gave a _______ bark at the stranger."] = "Vicious",
	["I will follow you ________ you go."] = "Wherever",
	["My dog stood _____ at the door when he heard a knock."] = "Guard",
	["The princess invited her best ______ to the royale ball."] = "Friend",
	["The place felt ________ as soon as I walked in."] = "Familiar",
	["The mermaid's _________ was a secret, known only to those who truly believed."] = "Existence",
	["The rain will _________ by afternoon."] = "Disappear",
	["She __________ forgot about the homework assignment."] = "Completely",
	["He placed the books in the correct ________."] = "Category",
	["The _________ of the story was full of magic and wonder."] = "Beginning",
	["Her __________ changed after the makeover."] = "Appearance",
	["Please help me _______ all of my goals this year."] = "Achieve",
}

local English = {}
English.__index = English

function English.new()
	local self = setmetatable({}, English)
	self.Running = false
	self._connections = {}
	return self
end

function English:Start(detector)
	self.Running = true
	local remote = ReplicatedStorage:FindFirstChild("EnglishClassRemote")
	if not remote then
		remote = ReplicatedStorage:WaitForChild("EnglishClassRemote", 10)
	end
	if not remote then return end
	self._remote = remote

	local conn = remote.OnClientEvent:Connect(function(action, data, timer)
		if not self.Running then return end
		if action ~= "Start" then return end
		if not data or type(data) ~= "table" then return end
		local question = data[1]
		local answers = data[2]
		if not question or not answers then return end

		task.spawn(function()
			task.wait(0.3)
			if not self.Running then return end
			local correct = EnglishAnswers[question]
			if correct then
				self._remote:FireServer(correct)
				return
			end
			for q, a in pairs(EnglishAnswers) do
				if string.find(question, string.sub(q, 1, 20), 1, true) then
					self._remote:FireServer(a)
					return
				end
			end
			if answers[1] then
				self._remote:FireServer(answers[1])
			end
		end)
	end)
	table.insert(self._connections, conn)
end

function English:Stop()
	self.Running = false
	for _, conn in ipairs(self._connections) do conn:Disconnect() end
	table.clear(self._connections)
	self._remote = nil
end

local function archeryEncodeWord(w)
	local half = math.floor(#w / 2)
	local left = string.sub(w, 1, half)
	local right = string.sub(w, half + 1)
	local lh = math.floor(#left / 2)
	local a = string.sub(left, 1, lh)
	local b = string.sub(left, lh + 1)
	local rh = math.floor(#right / 2)
	local c = string.sub(right, 1, rh)
	local d = string.sub(right, rh + 1)
	local combined = (string.reverse(c) .. string.reverse(d)) .. (string.reverse(a) .. string.reverse(b)) .. "/"
	local result = ""
	for i = 1, #combined do
		local ch = string.sub(combined, i, i)
		local pad = 255 - string.byte(ch)
		result = result .. string.rep("&", pad) .. string.rep("%", string.byte(ch))
	end
	return result
end

local function archeryEncode(str)
	local words = string.split(str, " ")
	local result = archeryEncodeWord(words[1])
	for i = 2, #words do
		result = result .. archeryEncodeWord(words[i])
	end
	return result
end

local function getArcheryToken()
	return archeryEncode("BarbieIsTheQueen")
end

local Archery = {}
Archery.__index = Archery

function Archery.new()
	local self = setmetatable({}, Archery)
	self.Running = false
	return self
end

function Archery:Start(detector)
	self.Running = true
	task.spawn(function()
		local archeryRemote = ReplicatedStorage:FindFirstChild("ArcheryRemote")
		if not archeryRemote then
			archeryRemote = ReplicatedStorage:WaitForChild("ArcheryRemote", 10)
		end
		if not archeryRemote then return end
		local fireArrow = archeryRemote:FindFirstChild("FireArrow")
		if not fireArrow then return end

		while self.Running do
			if LocalPlayer:GetAttribute("BowEnabled") then
				local target = self:_findTarget()
				if target then
					fireArrow:FireServer(CFrame.new(target), getArcheryToken())
					task.wait(0.5)
				else
					task.wait(0.3)
				end
			else
				task.wait(0.5)
			end
		end
	end)
end

function Archery:_findTarget()
	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = {workspace.Terrain}
	rayParams.IgnoreWater = true

	local tagged = game:GetService("CollectionService"):GetTagged("ArcheryRaycastInclude")
	local best = nil
	local bestDist = math.huge
	for _, obj in ipairs(tagged) do
		if not obj:IsA("BasePart") then continue end
		if obj.Transparency > 0.5 then continue end
		if not obj.CanQuery then continue end
		if not obj:IsDescendantOf(workspace) then continue end
		local dir = obj.Position - root.Position
		local dist = dir.Magnitude
		local hit = workspace:Raycast(root.Position, dir.Unit * dist, rayParams)
		if hit then continue end
		if dist < bestDist then
			bestDist = dist
			best = obj.Position
		end
	end

	if not best then
		local storage = workspace:FindFirstChild("ArcheryTempStorage")
		if storage then
			for _, obj in pairs(storage:GetDescendants()) do
				if not obj:IsA("BasePart") then continue end
				if obj.Transparency > 0.5 then continue end
				if not obj.CanQuery then continue end
				local dir = obj.Position - root.Position
				local dist = dir.Magnitude
				local hit = workspace:Raycast(root.Position, dir.Unit * dist, rayParams)
				if hit then continue end
				if dist < bestDist then
					bestDist = dist
					best = obj.Position
				end
			end
		end
	end

	return best
end

function Archery:Stop()
	self.Running = false
end

local HomeworkGame = {}
HomeworkGame.__index = HomeworkGame

function HomeworkGame.new()
	local self = setmetatable({}, HomeworkGame)
	self.Running = false
	self._vim = nil
	return self
end

function HomeworkGame:Start(detector)
	self.Running = true
	self._homeworkDone = false
	self._sittingDone = false
	self._makeupDone = false
	pcall(function() self._vim = game:GetService("VirtualInputManager") end)
	task.spawn(function()
		task.wait(1)
		while self.Running do
			if not self._homeworkDone then
				local did = self:_doAllHomework()
				if not did then
					self._homeworkDone = true
				end
			elseif not self._makeupDone then
				self:_doMakeup()
				self._makeupDone = true
			elseif not self._sittingDone then
				self:_doSitting()
				self._sittingDone = true
			else
				self:_doTpAndDiamonds()
				task.wait(5)
			end
			task.wait(1)
		end
	end)
end

function HomeworkGame:_pressKey(keyCode)
	if self._vim then
		pcall(function()
			self._vim:SendKeyEvent(true, keyCode, false, game)
			task.wait(0.05)
			self._vim:SendKeyEvent(false, keyCode, false, game)
		end)
	end
end

function HomeworkGame:_getArrowDirection(child)
	local name = string.lower(child.Name)
	if string.find(name, "up") or string.find(name, "top") then return "Up"
	elseif string.find(name, "down") or string.find(name, "bottom") then return "Down"
	elseif string.find(name, "left") then return "Left"
	elseif string.find(name, "right") then return "Right"
	end
	if child:IsA("ImageLabel") or child:IsA("ImageButton") then
		local rot = child.Rotation
		if rot >= -45 and rot < 45 then return "Right"
		elseif rot >= 45 and rot < 135 then return "Down"
		elseif rot >= -135 and rot < -45 then return "Up"
		else return "Left"
		end
	end
	return nil
end

function HomeworkGame:_doAllHomework()
	local char = LocalPlayer.Character
	if not char then return false end
	local humanoid = char:FindFirstChildWhichIsA("Humanoid")
	if not humanoid then return false end
	local backpack = LocalPlayer:FindFirstChild("Backpack")
	if not backpack then return false end

	local tools = {}
	for _, tool in pairs(backpack:GetChildren()) do
		if tool:IsA("Tool") and tool:GetAttribute("HomeworkId") and not tool:GetAttribute("Done") then
			table.insert(tools, tool)
		end
	end

	if #tools == 0 then return false end

	for _, tool in pairs(tools) do
		if not self.Running then return end
		humanoid:EquipTool(tool)
		task.wait(0.5)

		local hwGui = PlayerGui:FindFirstChild("RH4Homework")
		if not hwGui then continue end

		local doBtn = hwGui:FindFirstChild("DoHomeworkButton")
		if doBtn then
			local waited = 0
			while not doBtn.Visible and waited < 3 and self.Running do
				task.wait(0.1)
				waited = waited + 0.1
			end
			if doBtn.Visible then
				local btn = doBtn:FindFirstChild("Button")
				if btn then
					local ok = pcall(function() firesignal(btn.MouseButton1Click) end)
					if not ok then pcall(function() btn.MouseButton1Click:Fire() end) end
				end
				task.wait(0.5)
			end
		end

		local withQuest = hwGui:FindFirstChild("WithQuest")
		if not withQuest or not withQuest.Visible then continue end

		local recipe = withQuest:FindFirstChild("recipe")
		local screenButtons = withQuest:FindFirstChild("ScreenButtons")
		if not recipe then continue end

		local dirKeys = {
			Up = Enum.KeyCode.W, Down = Enum.KeyCode.S,
			Left = Enum.KeyCode.A, Right = Enum.KeyCode.D
		}

		for step = 1, 20 do
			if not self.Running then return end
			if not withQuest.Visible then break end
			task.wait(0.25)

			local arrows = {}
			for _, child in pairs(recipe:GetChildren()) do
				if not child:IsA("GuiObject") then continue end
				if not child.Visible then continue end
				local x = child.Position.X.Scale + child.Position.X.Offset / 1000
				table.insert(arrows, { obj = child, x = x })
			end
			table.sort(arrows, function(a, b) return a.x < b.x end)

			local firstArrow = arrows[1]
			if not firstArrow then continue end

			local dir = self:_getArrowDirection(firstArrow.obj)
			if not dir then continue end

			if screenButtons then
				local dirBtn = screenButtons:FindFirstChild(dir)
				if dirBtn then
					local b = dirBtn:FindFirstChild("Button") or dirBtn:FindFirstChildWhichIsA("TextButton") or dirBtn:FindFirstChildWhichIsA("ImageButton")
					if b then
						pcall(function() firesignal(b.MouseButton1Click) end)
					elseif dirBtn:IsA("TextButton") or dirBtn:IsA("ImageButton") then
						pcall(function() firesignal(dirBtn.MouseButton1Click) end)
					end
				end
			end

			if dirKeys[dir] then
				self:_pressKey(dirKeys[dir])
			end
		end

		task.wait(1)
		pcall(function() humanoid:UnequipTools() end)
		task.wait(0.3)
	end
	return true
end


HomeworkGame._seatGroups = {
	"SideOfPoolSeats", "ShallowPoolSeats", "InfinityEdgeSeats",
	"ConversationPitSeats", "BeachViewRailingSeats", "FirepitSeats", "FireplaceSeats",
}

function HomeworkGame:_findSeatInGroup(groupName)
	local bayBay = workspace:FindFirstChild("MainMapBayBay")
	if not bayBay then return nil end
	local group = bayBay:FindFirstChild(groupName)
	if not group then return nil end
	for _, desc in pairs(group:GetDescendants()) do
		if desc:IsA("Seat") and not desc.Occupant then
			return desc
		end
	end
	for _, desc in pairs(group:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			return desc
		end
	end
	return nil
end

function HomeworkGame:_isBarFull()
	for _, gui in pairs(PlayerGui:GetChildren()) do
		if not gui:IsA("ScreenGui") or not gui.Enabled then continue end
		for _, desc in pairs(gui:GetDescendants()) do
			if desc:IsA("GuiObject") and desc.Visible then
				local n = string.lower(desc.Name)
				if string.find(n, "bar") or string.find(n, "progress") or string.find(n, "fill") then
					if desc:IsA("Frame") then
						local size = desc.Size.X.Scale
						if size >= 0.95 then return true end
					end
				end
			end
		end
	end
	return false
end

function HomeworkGame:_sitAtSeat(seat)
	local char = LocalPlayer.Character
	if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildWhichIsA("Humanoid")
	if not root or not hum then return end

	if seat:IsA("ProximityPrompt") then
		local parent = seat.Parent
		if parent and parent:IsA("BasePart") then
			root.CFrame = parent.CFrame * CFrame.new(0, 2, 0)
		elseif parent then
			local part = parent:FindFirstChildWhichIsA("BasePart")
			if part then root.CFrame = part.CFrame * CFrame.new(0, 2, 0) end
		end
		task.wait(0.3)
		pcall(function() fireproximityprompt(seat) end)
	elseif seat:IsA("Seat") then
		root.CFrame = seat.CFrame * CFrame.new(0, 2, 0)
		task.wait(0.3)
		pcall(function() seat:Sit(hum) end)
	end
end

function HomeworkGame:_doSitting()
	for _, groupName in ipairs(self._seatGroups) do
		if not self.Running then return end
		local seat = self:_findSeatInGroup(groupName)
		if not seat then continue end

		self:_sitAtSeat(seat)
		task.wait(1)

		for _ = 1, 10 do
			if not self.Running then return end
			task.wait(1)
		end
		task.wait(0.5)

		local char = LocalPlayer.Character
		if char then
			local hum = char:FindFirstChildWhichIsA("Humanoid")
			if hum and hum.Sit then hum.Jump = true end
		end
		task.wait(1)
	end
end

function HomeworkGame:_getDiamondCount()
	local rh4 = PlayerGui:FindFirstChild("RH4Classes")
	if not rh4 then return nil, nil end
	local ann = rh4:FindFirstChild("AnnouncementFrame")
	if not ann then return nil, nil end
	local counter = ann:FindFirstChild("MaxDiamondPickUpCounter")
	if not counter or not counter.Visible then return nil, nil end
	local label = counter:FindFirstChild("DiamondCounter")
	if not label then return nil, nil end
	local cur, max = string.match(label.Text, "(%d+)/(%d+)")
	if cur and max then return tonumber(cur), tonumber(max) end
	return nil, nil
end

HomeworkGame._makeupKeywords = {
	"brush", "hairbrush", "mirror", "lipstick", "makeup", "cosmetic",
	"blush", "mascara", "comb", "perfume", "nail", "powder", "gloss",
}

function HomeworkGame:_findMakeupTools()
	local found = {}
	local backpack = LocalPlayer:FindFirstChild("Backpack")
	local char = LocalPlayer.Character
	local haveNames = {}
	if backpack then
		for _, tool in pairs(backpack:GetChildren()) do
			if tool:IsA("Tool") then haveNames[string.lower(tool.Name)] = true end
		end
	end
	if char then
		for _, tool in pairs(char:GetChildren()) do
			if tool:IsA("Tool") then haveNames[string.lower(tool.Name)] = true end
		end
	end

	local bathroom = workspace:FindFirstChild("MorningBathroom")
	local searchAreas = {}
	if bathroom then table.insert(searchAreas, bathroom) end
	local bayBay = workspace:FindFirstChild("MainMapBayBay")
	if bayBay then table.insert(searchAreas, bayBay) end
	table.insert(searchAreas, workspace)

	for _, area in pairs(searchAreas) do
		for _, desc in pairs(area:GetDescendants()) do
			if desc:IsA("Tool") then
				local n = string.lower(desc.Name)
				if haveNames[n] then continue end
				for _, kw in pairs(self._makeupKeywords) do
					if string.find(n, kw) then
						table.insert(found, desc)
						break
					end
				end
			elseif desc:IsA("ProximityPrompt") then
				local parent = desc.Parent
				if parent then
					local n = string.lower(parent.Name)
					for _, kw in pairs(self._makeupKeywords) do
						if string.find(n, kw) then
							table.insert(found, { prompt = desc, part = parent })
							break
						end
					end
				end
			end
		end
		if area == workspace then break end
	end
	return found
end

function HomeworkGame:_doMakeup()
	local char = LocalPlayer.Character
	if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildWhichIsA("Humanoid")
	if not root or not hum then return end

	local items = self:_findMakeupTools()
	for _, item in pairs(items) do
		if not self.Running then return end
		if item.prompt then
			local part = item.part
			if part:IsA("BasePart") then
				root.CFrame = part.CFrame * CFrame.new(0, 2, 0)
			elseif part:FindFirstChildWhichIsA("BasePart") then
				root.CFrame = part:FindFirstChildWhichIsA("BasePart").CFrame * CFrame.new(0, 2, 0)
			end
			task.wait(0.3)
			pcall(function() fireproximityprompt(item.prompt) end)
			task.wait(0.5)
		elseif item:IsA("Tool") then
			local handle = item:FindFirstChild("Handle") or item:FindFirstChildWhichIsA("BasePart")
			if handle then
				root.CFrame = handle.CFrame * CFrame.new(0, 2, 0)
				task.wait(0.3)
				pcall(function() firetouchinterest(root, handle, 0) end)
				task.wait(0.1)
				pcall(function() firetouchinterest(root, handle, 1) end)
			end
			task.wait(0.5)
		end
	end

	local backpack = LocalPlayer:FindFirstChild("Backpack")
	if not backpack then return end
	for _, tool in pairs(backpack:GetChildren()) do
		if not self.Running then return end
		if not tool:IsA("Tool") then continue end
		local n = string.lower(tool.Name)
		local isMakeup = false
		for _, kw in pairs(self._makeupKeywords) do
			if string.find(n, kw) then isMakeup = true break end
		end
		if not isMakeup then continue end

		hum:EquipTool(tool)
		task.wait(0.5)

		for _ = 1, 10 do
			if not self.Running then return end
			task.wait(1)
		end
		task.wait(0.3)
		pcall(function() hum:UnequipTools() end)
		task.wait(0.5)
	end
end

function HomeworkGame:_findSpawnArea()
	for _, desc in pairs(workspace:GetDescendants()) do
		if desc:IsA("SpawnLocation") then
			return desc.CFrame + Vector3.new(0, 3, 0)
		end
	end
	return nil
end

function HomeworkGame:_doTpAndDiamonds()
	if not self.Running then return end
	local cur, max = self:_getDiamondCount()
	if not cur or not max then return end
	if cur >= max then return end

	local char = LocalPlayer.Character
	if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return end

	local savedPos = root.CFrame
	local spawnCF = self:_findSpawnArea()
	if spawnCF then
		root.CFrame = spawnCF
		task.wait(1)
	end

	local folder = workspace:FindFirstChild("CollectibleDiamonds")
	if not folder then
		if spawnCF then root.CFrame = savedPos end
		return
	end

	for _, diamond in pairs(folder:GetChildren()) do
		if not self.Running then break end
		cur, max = self:_getDiamondCount()
		if cur and max and cur >= max then break end
		local part = diamond:IsA("BasePart") and diamond or diamond:FindFirstChildWhichIsA("BasePart")
		if not part or not part.Parent then continue end
		root.CFrame = part.CFrame
		task.wait(0.15)
		pcall(function() firetouchinterest(root, part, 0) end)
		task.wait(0.1)
		pcall(function() firetouchinterest(root, part, 1) end)
		task.wait(0.2)
	end

	if root and root.Parent then
		root.CFrame = savedPos
	end
end

function HomeworkGame:Stop()
	self.Running = false
	self._vim = nil
	self._homeworkDone = false
	self._makeupDone = false
	self._sittingDone = false
end

local Goodnight = {}
Goodnight.__index = Goodnight

function Goodnight.new()
	local self = setmetatable({}, Goodnight)
	self.Running = false
	return self
end

function Goodnight:Start(detector)
	self.Running = true
	task.spawn(function()
		task.wait(1)
		while self.Running do
			self:_doSleep()
			task.wait(2)
		end
	end)
end

function Goodnight:_findBed()
	for _, obj in pairs(workspace:GetDescendants()) do
		if not obj:IsA("BasePart") then continue end
		local name = string.lower(obj.Name)
		if string.find(name, "bed") or string.find(name, "mattress") or string.find(name, "sleep") then
			local pp = obj:FindFirstChildOfClass("ProximityPrompt")
			local cd = obj:FindFirstChildOfClass("ClickDetector")
			if pp or cd or obj:IsA("Seat") then
				return obj
			end
		end
	end
	for _, obj in pairs(workspace:GetDescendants()) do
		if obj:IsA("Model") then
			local name = string.lower(obj.Name)
			if string.find(name, "bed") or string.find(name, "sleep") then
				local part = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
				if part then return part end
			end
		end
	end
	return nil
end

function Goodnight:_clickSleepEmote()
	local priorities = { "all tucked in", "supreme plush" }
	local fallbacks = { "tucked", "sleep", "plush", "relax", "vampire", "goodnight", "nap", "bed" }

	local function findBtnInGui(gui, keywords)
		for _, desc in pairs(gui:GetDescendants()) do
			if not desc:IsA("GuiObject") then continue end
			if desc:IsA("TextButton") or desc:IsA("ImageButton") then
				local name = string.lower(desc.Name)
				local txt = desc:IsA("TextButton") and string.lower(desc.Text) or ""
				for _, kw in ipairs(keywords) do
					if string.find(name, kw) or string.find(txt, kw) then
						pcall(function() firesignal(desc.MouseButton1Click) end)
						return true
					end
				end
			end
			if desc:IsA("TextLabel") then
				local txt = string.lower(desc.Text)
				for _, kw in ipairs(keywords) do
					if string.find(txt, kw) then
						local p = desc.Parent
						if p then
							local btn = nil
							if p:IsA("TextButton") or p:IsA("ImageButton") then
								btn = p
							else
								btn = p:FindFirstChildWhichIsA("TextButton") or p:FindFirstChildWhichIsA("ImageButton")
								if not btn then
									local gp = p.Parent
									if gp and (gp:IsA("TextButton") or gp:IsA("ImageButton")) then
										btn = gp
									elseif gp then
										btn = gp:FindFirstChildWhichIsA("TextButton") or gp:FindFirstChildWhichIsA("ImageButton")
									end
								end
							end
							if btn then
								pcall(function() firesignal(btn.MouseButton1Click) end)
								return true
							end
						end
					end
				end
			end
		end
		return false
	end

	for _, gui in pairs(PlayerGui:GetChildren()) do
		if not gui:IsA("ScreenGui") or not gui.Enabled then continue end
		if findBtnInGui(gui, priorities) then return true end
	end
	for _, gui in pairs(PlayerGui:GetChildren()) do
		if not gui:IsA("ScreenGui") or not gui.Enabled then continue end
		if findBtnInGui(gui, fallbacks) then return true end
	end
	return false
end

function Goodnight:_clickTab(tabName)
	for _, gui in pairs(PlayerGui:GetChildren()) do
		if not gui:IsA("ScreenGui") or not gui.Enabled then continue end
		for _, desc in pairs(gui:GetDescendants()) do
			if not desc:IsA("GuiObject") then continue end
			if (desc:IsA("TextButton") or desc:IsA("ImageButton")) then
				local name = string.lower(desc.Name)
				local txt = desc:IsA("TextButton") and string.lower(desc.Text) or ""
				if string.find(name, tabName) or string.find(txt, tabName) then
					pcall(function() firesignal(desc.MouseButton1Click) end)
					return true
				end
			end
			if desc:IsA("TextLabel") then
				local txt = string.lower(desc.Text)
				if string.find(txt, tabName) then
					local p = desc.Parent
					if p and (p:IsA("TextButton") or p:IsA("ImageButton")) then
						pcall(function() firesignal(p.MouseButton1Click) end)
						return true
					end
				end
			end
		end
	end
	return false
end

function Goodnight:_doSleep()
	local char = LocalPlayer.Character
	if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local hum = char:FindFirstChildWhichIsA("Humanoid")
	if not hum then return end

	if hum.Sit then return end

	local bed = self:_findBed()
	if not bed then return end

	root.CFrame = bed.CFrame * CFrame.new(0, 3, 0)
	task.wait(0.5)

	local pp = bed:FindFirstChildOfClass("ProximityPrompt")
	if pp then pcall(function() fireproximityprompt(pp) end) end
	local cd = bed:FindFirstChildOfClass("ClickDetector")
	if cd then pcall(function() fireclickdetector(cd) end) end
	if bed:IsA("Seat") and not bed.Occupant then
		pcall(function() bed:Sit(hum) end)
	end
	task.wait(1)

	self:_clickTab("sleep")
	task.wait(0.5)

	for attempt = 1, 15 do
		if not self.Running then return end
		if self:_clickSleepEmote() then break end
		if attempt == 5 then
			self:_clickTab("sleep")
			task.wait(0.3)
		end
		task.wait(0.5)
	end

	while self.Running and hum.Sit do
		task.wait(1)
	end
end

function Goodnight:Stop()
	self.Running = false
end

local Breakfast = {}
Breakfast.__index = Breakfast

function Breakfast.new()
	local self = setmetatable({}, Breakfast)
	self.Running = false
	return self
end

function Breakfast:Start(detector)
	self.Running = true
	task.spawn(function()
		task.wait(1)
		while self.Running do
			self:_doBreakfast()
			task.wait(3)
		end
	end)
end

function Breakfast:_getRoot()
	local char = LocalPlayer.Character
	if not char then return nil, nil end
	return char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildWhichIsA("Humanoid")
end

function Breakfast:_findZone(keywords)
	local searchAreas = {}
	local caf = workspace:FindFirstChild("Cafeteria")
	if caf then table.insert(searchAreas, caf) end
	for _, child in pairs(workspace:GetChildren()) do
		local n = string.lower(child.Name)
		if string.find(n, "breakfast") or string.find(n, "cafe") or string.find(n, "food") or string.find(n, "lunch") then
			table.insert(searchAreas, child)
		end
	end
	table.insert(searchAreas, workspace)
	for _, area in pairs(searchAreas) do
		for _, desc in pairs(area:GetDescendants()) do
			if desc:IsA("BasePart") then
				local n = string.lower(desc.Name)
				for _, kw in pairs(keywords) do
					if string.find(n, kw) then return desc end
				end
			end
		end
		if area == workspace then break end
	end
	return nil
end

function Breakfast:_findTrayZone()
	return self:_findZone({"tray", "pickup", "pick up", "grabtray", "trayzone", "traypick"})
end

function Breakfast:_findPayZone()
	return self:_findZone({"checkout", "check out", "pay", "register", "cashier", "aftercheckout"})
end

function Breakfast:_tpIntoZone(zone)
	local root = self:_getRoot()
	if not root or not zone then return false end
	root.CFrame = zone.CFrame + Vector3.new(0, 2, 0)
	task.wait(0.3)
	pcall(function() firetouchinterest(root, zone, 0) end)
	task.wait(0.1)
	pcall(function() firetouchinterest(root, zone, 1) end)
	task.wait(0.5)
	local pp = zone:FindFirstChildOfClass("ProximityPrompt")
	if pp then pcall(function() fireproximityprompt(pp) end) end
	local cd = zone:FindFirstChildOfClass("ClickDetector")
	if cd then pcall(function() fireclickdetector(cd) end) end
	return true
end

function Breakfast:_openOrderGui()
	local searchAreas = {}
	local caf = workspace:FindFirstChild("Cafeteria")
	if caf then table.insert(searchAreas, caf) end
	for _, child in pairs(workspace:GetChildren()) do
		local n = string.lower(child.Name)
		if string.find(n, "breakfast") or string.find(n, "cafe") or string.find(n, "food") then
			table.insert(searchAreas, child)
		end
	end
	table.insert(searchAreas, workspace)
	for _, area in pairs(searchAreas) do
		for _, desc in pairs(area:GetDescendants()) do
			if desc:IsA("ProximityPrompt") then
				local n = string.lower(desc.Parent.Name)
				if string.find(n, "order") or string.find(n, "menu") or string.find(n, "phone") or string.find(n, "lady") or string.find(n, "npc") or string.find(n, "cafe") then
					local root = self:_getRoot()
					if root then
						local part = desc.Parent:IsA("BasePart") and desc.Parent or desc.Parent:FindFirstChildWhichIsA("BasePart")
						if part then root.CFrame = part.CFrame * CFrame.new(0, 0, -4) end
					end
					task.wait(0.3)
					pcall(function() fireproximityprompt(desc) end)
					return true
				end
			end
		end
		if area == workspace then break end
	end
	for _, area in pairs(searchAreas) do
		for _, desc in pairs(area:GetDescendants()) do
			if desc:IsA("ProximityPrompt") then
				local root = self:_getRoot()
				if root then
					local part = desc.Parent:IsA("BasePart") and desc.Parent or desc.Parent:FindFirstChildWhichIsA("BasePart")
					if part then root.CFrame = part.CFrame * CFrame.new(0, 0, -4) end
				end
				task.wait(0.3)
				pcall(function() fireproximityprompt(desc) end)
				return true
			end
		end
		if area == workspace then break end
	end
	return false
end

function Breakfast:_findCategoryTabs()
	local tabs = {}
	for _, gui in pairs(PlayerGui:GetChildren()) do
		if not gui:IsA("ScreenGui") or not gui.Enabled then continue end
		for _, desc in pairs(gui:GetDescendants()) do
			if not desc:IsA("GuiObject") then continue end
			if not desc.Visible then continue end
			if desc:IsA("TextButton") or desc:IsA("ImageButton") then
				local txt = desc:IsA("TextButton") and string.lower(desc.Text) or ""
				local name = string.lower(desc.Name)
				local isCat = string.find(name, "tab") or string.find(name, "category") or string.find(name, "section")
					or string.find(txt, "dish") or string.find(txt, "drink") or string.find(txt, "dessert")
					or string.find(txt, "snack") or string.find(txt, "food") or string.find(txt, "beverage")
					or string.find(txt, "main") or string.find(txt, "side") or string.find(txt, "breakfast")
					or string.find(txt, "appetizer") or string.find(txt, "entree") or string.find(txt, "salad")
					or string.find(name, "dish") or string.find(name, "drink") or string.find(name, "dessert")
					or string.find(name, "snack") or string.find(name, "food") or string.find(name, "beverage")
				if isCat then
					table.insert(tabs, desc)
				end
			end
		end
	end
	return tabs
end

function Breakfast:_findOrderItems()
	local items = {}
	for _, gui in pairs(PlayerGui:GetChildren()) do
		if not gui:IsA("ScreenGui") or not gui.Enabled then continue end
		for _, desc in pairs(gui:GetDescendants()) do
			if not desc:IsA("GuiObject") then continue end
			if not desc.Visible then continue end
			if desc:IsA("TextButton") or desc:IsA("ImageButton") then
				local parent = desc.Parent
				if parent and parent:IsA("GuiObject") then
					local pn = string.lower(parent.Name)
					if string.find(pn, "scroll") or string.find(pn, "list") or string.find(pn, "grid") or string.find(pn, "item") or string.find(pn, "content") then
						table.insert(items, desc)
					end
				end
				local name = string.lower(desc.Name)
				if string.find(name, "item") or string.find(name, "food") or string.find(name, "product") then
					local found = false
					for _, v in pairs(items) do if v == desc then found = true break end end
					if not found then table.insert(items, desc) end
				end
			end
		end
	end
	return items
end

function Breakfast:_clickGreenConfirm()
	for _, gui in pairs(PlayerGui:GetChildren()) do
		if not gui:IsA("ScreenGui") or not gui.Enabled then continue end
		for _, desc in pairs(gui:GetDescendants()) do
			if not desc:IsA("GuiObject") or not desc.Visible then continue end
			if desc:IsA("ImageButton") or desc:IsA("TextButton") then
				local name = string.lower(desc.Name)
				local txt = desc:IsA("TextButton") and string.lower(desc.Text) or ""
				if string.find(name, "confirm") or string.find(name, "check") or string.find(name, "accept")
					or string.find(name, "buy") or string.find(name, "pay") or string.find(name, "green")
					or string.find(name, "purchase") or string.find(name, "done") or string.find(name, "submit")
					or string.find(txt, "confirm") or string.find(txt, "pay") or string.find(txt, "buy")
					or string.find(txt, "done") or string.find(txt, "checkout") or string.find(txt, "purchase") then
					pcall(function() firesignal(desc.MouseButton1Click) end)
					return true
				end
				if desc:IsA("ImageButton") then
					if desc.ImageColor3.G > 0.5 and desc.ImageColor3.R < 0.4 then
						pcall(function() firesignal(desc.MouseButton1Click) end)
						return true
					end
				end
				if desc.BackgroundColor3.G > 0.5 and desc.BackgroundColor3.R < 0.4 then
					pcall(function() firesignal(desc.MouseButton1Click) end)
					return true
				end
			end
		end
	end
	return false
end

function Breakfast:_orderFromCategories()
	local tabs = self:_findCategoryTabs()
	if #tabs > 0 then
		for _, tab in pairs(tabs) do
			if not self.Running then return end
			pcall(function() firesignal(tab.MouseButton1Click) end)
			task.wait(0.5)
			local items = self:_findOrderItems()
			if #items > 0 then
				pcall(function() firesignal(items[1].MouseButton1Click) end)
				task.wait(0.3)
			end
		end
	else
		local items = self:_findOrderItems()
		if #items > 0 then
			pcall(function() firesignal(items[1].MouseButton1Click) end)
			task.wait(0.3)
		end
	end
	task.wait(0.3)
	self:_clickGreenConfirm()
end

function Breakfast:_doBreakfast()
	if not self.Running then return end

	local trayZone = self:_findTrayZone()
	if trayZone then
		self:_tpIntoZone(trayZone)
		task.wait(1)
	end
	if not self.Running then return end

	self:_openOrderGui()
	task.wait(1)
	if not self.Running then return end

	self:_orderFromCategories()
	task.wait(1)
	if not self.Running then return end

	local payZone = self:_findPayZone()
	if payZone then
		self:_tpIntoZone(payZone)
		task.wait(1)
	end
	if not self.Running then return end

	for _ = 1, 15 do
		if not self.Running then return end
		if self:_clickGreenConfirm() then break end
		task.wait(0.3)
	end
	task.wait(0.5)

	if not self.Running then return end
	self:_sitAndEat()
	task.wait(0.5)

	if not self.Running then return end
	self:_returnTray()
end

function Breakfast:_findEatTable()
	local searchAreas = {}
	local caf = workspace:FindFirstChild("Cafeteria")
	if caf then table.insert(searchAreas, caf) end
	for _, child in pairs(workspace:GetChildren()) do
		local n = string.lower(child.Name)
		if string.find(n, "breakfast") or string.find(n, "cafe") or string.find(n, "dining") then
			table.insert(searchAreas, child)
		end
	end
	table.insert(searchAreas, workspace)
	for _, area in pairs(searchAreas) do
		for _, desc in pairs(area:GetDescendants()) do
			if (desc:IsA("Seat") or desc:IsA("VehicleSeat")) and not desc.Occupant then
				return desc
			end
		end
		if area == workspace then break end
	end
	return nil
end

function Breakfast:_clickFood()
	for _, gui in pairs(PlayerGui:GetChildren()) do
		if not gui:IsA("ScreenGui") or not gui.Enabled then continue end
		for _, desc in pairs(gui:GetDescendants()) do
			if not desc:IsA("GuiObject") or not desc.Visible then continue end
			if desc:IsA("TextButton") or desc:IsA("ImageButton") then
				local name = string.lower(desc.Name)
				local txt = desc:IsA("TextButton") and string.lower(desc.Text) or ""
				if string.find(name, "bite") or string.find(name, "eat") or string.find(name, "food")
					or string.find(txt, "bite") or string.find(txt, "eat")
					or string.find(name, "yogurt") or string.find(name, "dish") then
					pcall(function() firesignal(desc.MouseButton1Click) end)
					return true
				end
			end
		end
	end
	return false
end

function Breakfast:_sitAndEat()
	local root, hum = self:_getRoot()
	if not root or not hum then return end

	local seat = self:_findEatTable()
	if seat then
		root.CFrame = seat.CFrame * CFrame.new(0, 2, 0)
		task.wait(0.3)
		pcall(function() seat:Sit(hum) end)
		task.wait(0.5)
	end

	for _ = 1, 30 do
		if not self.Running then return end
		if not self:_clickFood() then break end
		task.wait(0.8)
	end

	if hum.Sit then hum.Jump = true end
	task.wait(0.3)
end

function Breakfast:_returnTray()
	local root = self:_getRoot()
	if not root then return end

	local traySurface = nil
	pcall(function()
		for _, v in next, getnilinstances() do
			if v.ClassName == "Part" and v.Name == "PlacedTraySurface" then
				traySurface = v
				break
			end
		end
	end)

	if not traySurface then
		local caf = workspace:FindFirstChild("Cafeteria")
		if caf then
			traySurface = caf:FindFirstChild("PlacedTraySurface", true)
		end
	end
	if not traySurface then
		traySurface = workspace:FindFirstChild("PlacedTraySurface", true)
	end

	if traySurface then
		root.CFrame = traySurface.CFrame * CFrame.new(0, 3, 0)
		task.wait(0.3)
		pcall(function() firetouchinterest(root, traySurface, 0) end)
		task.wait(0.1)
		pcall(function() firetouchinterest(root, traySurface, 1) end)
		task.wait(0.5)
		local pp = traySurface:FindFirstChildOfClass("ProximityPrompt")
		if pp then pcall(function() fireproximityprompt(pp) end) end
		local cd = traySurface:FindFirstChildOfClass("ClickDetector")
		if cd then pcall(function() fireclickdetector(cd) end) end
	end
end

function Breakfast:Stop()
	self.Running = false
end

local BatonSwim = {}
BatonSwim.__index = BatonSwim

function BatonSwim.new()
	local self = setmetatable({}, BatonSwim)
	self.Running = false
	self._returnZone = nil
	return self
end

function BatonSwim:Start(detector)
	self.Running = true
	self._startPos = nil
	local char = LocalPlayer.Character
	if char then
		local root = char:FindFirstChild("HumanoidRootPart")
		if root then self._startPos = root.CFrame end
	end
	task.spawn(function()
		self:_findReturnZone()
		while self.Running do
			self:_doRound()
			task.wait(1)
		end
	end)
end

function BatonSwim:_getRoot()
	local char = LocalPlayer.Character
	if not char then return nil end
	return char:FindFirstChild("HumanoidRootPart")
end

function BatonSwim:_findReturnZone()
	local model = workspace:FindFirstChild("BatonSwimMinigame")
	if not model then
		for _, child in pairs(workspace:GetChildren()) do
			if string.find(string.lower(child.Name), "baton") then
				model = child
				break
			end
		end
	end
	if not model then return end
	for _, child in pairs(model:GetDescendants()) do
		local name = string.lower(child.Name)
		if child:IsA("BasePart") and (string.find(name, "return") or string.find(name, "drop") or string.find(name, "finish") or string.find(name, "goal") or string.find(name, "deliver") or string.find(name, "deposit") or string.find(name, "start") or string.find(name, "begin") or string.find(name, "end")) then
			self._returnZone = child
			return
		end
	end
	for _, child in pairs(model:GetDescendants()) do
		if child:IsA("BasePart") and child:FindFirstChildOfClass("ProximityPrompt") then
			local name = string.lower(child.Name)
			if not string.find(name, "baton") then
				self._returnZone = child
				return
			end
		end
	end
	local start = model:FindFirstChild("Start") or model:FindFirstChild("StartPlatform") or model:FindFirstChild("Platform")
	if start then
		local part = start:IsA("BasePart") and start or start:FindFirstChildWhichIsA("BasePart")
		if part then self._returnZone = part end
	end
end

function BatonSwim:_findMyBaton(batonsFolder)
	local username = LocalPlayer.Name
	local displayName = LocalPlayer.DisplayName
	for _, baton in pairs(batonsFolder:GetChildren()) do
		local name = baton.Name
		if string.find(name, username) or string.find(name, displayName) then
			local main = baton:FindFirstChild("Main") or baton:FindFirstChildWhichIsA("BasePart")
			if main and main:IsA("BasePart") and main.Transparency < 0.9 then
				return { baton = baton, main = main }
			end
		end
	end
	return nil
end

function BatonSwim:_grabBaton(root, baton)
	pcall(function() firetouchinterest(root, baton.main, 0) end)
	task.wait(0.05)
	pcall(function() firetouchinterest(root, baton.main, 1) end)
	task.wait(0.1)
	for _, desc in pairs(baton.baton:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then pcall(function() fireproximityprompt(desc) end) end
		if desc:IsA("ClickDetector") then pcall(function() fireclickdetector(desc) end) end
		if (desc:IsA("TextButton") or desc:IsA("ImageButton")) and desc:IsA("GuiObject") and desc.Visible then
			pcall(function() firesignal(desc.MouseButton1Click) end)
		end
	end
	local pp = baton.main:FindFirstChildOfClass("ProximityPrompt")
	if pp then pcall(function() fireproximityprompt(pp) end) end
	local cd = baton.main:FindFirstChildOfClass("ClickDetector")
	if cd then pcall(function() fireclickdetector(cd) end) end
end

function BatonSwim:_findClosestBaton(batonsFolder, root)
	local closest = nil
	local closestDist = math.huge
	for _, baton in pairs(batonsFolder:GetChildren()) do
		local main = baton:FindFirstChild("Main") or baton:FindFirstChildWhichIsA("BasePart")
		if not main or not main:IsA("BasePart") then continue end
		if main.Transparency >= 0.9 then continue end
		local dist = (main.Position - root.Position).Magnitude
		if dist < closestDist then
			closestDist = dist
			closest = { baton = baton, main = main }
		end
	end
	return closest
end

function BatonSwim:_doRound()
	local root = self:_getRoot()
	if not root then return end

	local model = workspace:FindFirstChild("BatonSwimMinigame")
	if not model then
		for _, child in pairs(workspace:GetChildren()) do
			if string.find(string.lower(child.Name), "baton") then
				model = child
				break
			end
		end
	end
	if not model then return end
	local batonsFolder = model:FindFirstChild("Batons")
	if not batonsFolder then
		for _, child in pairs(model:GetChildren()) do
			if string.find(string.lower(child.Name), "baton") and not child:IsA("BasePart") then
				batonsFolder = child
				break
			end
		end
	end
	if not batonsFolder then batonsFolder = model end

	local myBaton = self:_findMyBaton(batonsFolder)
	if not myBaton then
		myBaton = self:_findClosestBaton(batonsFolder, root)
	end
	if not myBaton then return end

	local preGrabPos = root.CFrame

	root.CFrame = myBaton.main.CFrame * CFrame.new(0, 2, 0)
	task.wait(0.3)
	self:_grabBaton(root, myBaton)
	task.wait(0.3)
	self:_grabBaton(root, myBaton)

	for i = 1, 16 do
		if not self.Running then return end
		task.wait(1)
	end
	if not self.Running then return end

	root.CFrame = preGrabPos
	task.wait(1)
end

function BatonSwim:Stop()
	self.Running = false
	self._returnZone = nil
end

local Basketball = {}
Basketball.__index = Basketball

function Basketball.new()
	local self = setmetatable({}, Basketball)
	self.Running = false
	return self
end

function Basketball:Start(detector)
	self.Running = true
	self._baskets = 0
	task.spawn(function()
		task.wait(1)
		while self.Running and self._baskets < 20 do
			self:_doRound()
			task.wait(0.5)
		end
	end)
end

function Basketball:_getRoot()
	local char = LocalPlayer.Character
	if not char then return nil end
	return char:FindFirstChild("HumanoidRootPart")
end

function Basketball:_getBall()
	local char = LocalPlayer.Character
	if char then
		for _, tool in pairs(char:GetChildren()) do
			if tool:IsA("Tool") and tool:GetAttribute("BasketballID") then return tool end
		end
	end
	local backpack = LocalPlayer:FindFirstChild("Backpack")
	if backpack then
		for _, tool in pairs(backpack:GetChildren()) do
			if tool:IsA("Tool") and tool:GetAttribute("BasketballID") then return tool end
		end
	end
	return nil
end

function Basketball:_grabBall()
	local root = self:_getRoot()
	if not root then return end
	local bball = workspace:FindFirstChild("Basketball")
	if not bball then return end
	local giver = bball:FindFirstChild("BallGiver")
	if not giver then return end
	local part = giver:IsA("BasePart") and giver or giver:FindFirstChildWhichIsA("BasePart")
	if not part then
		if giver:IsA("Model") then part = giver.PrimaryPart or giver:FindFirstChildWhichIsA("BasePart") end
	end
	if not part then return end
	root.CFrame = part.CFrame + Vector3.new(0, 2, 0)
	task.wait(0.2)
	local pp = giver:FindFirstChildWhichIsA("ProximityPrompt", true)
	if pp then
		pcall(function() fireproximityprompt(pp) end)
	else
		pcall(function() firetouchinterest(root, part, 0) end)
		task.wait(0.05)
		pcall(function() firetouchinterest(root, part, 1) end)
	end
	local cd = giver:FindFirstChildWhichIsA("ClickDetector", true)
	if cd then pcall(function() fireclickdetector(cd) end) end
end

function Basketball:_findHoop()
	local bball = workspace:FindFirstChild("Basketball")
	if not bball then return nil end
	local hoop = bball:FindFirstChild("hoop")
	if not hoop then return nil end
	local part = nil
	if hoop:IsA("BasePart") then
		part = hoop
	elseif hoop:IsA("Model") then
		part = hoop.PrimaryPart or hoop:FindFirstChildWhichIsA("BasePart")
	end
	return part
end

function Basketball:_doRound()
	local root = self:_getRoot()
	if not root then return end
	local ball = self:_getBall()
	if not ball then
		self:_grabBall()
		task.wait(0.5)
		ball = self:_getBall()
		if not ball then return end
	end
	local char = LocalPlayer.Character
	if not char then return end
	local humanoid = char:FindFirstChildWhichIsA("Humanoid")
	if humanoid and ball.Parent ~= char then
		humanoid:EquipTool(ball)
		task.wait(0.3)
	end
	local hoop = self:_findHoop()
	if not hoop then return end

	local bball = workspace:FindFirstChild("Basketball")
	local bin = bball and bball:FindFirstChild("BasketballBin")
	if bin then
		local binPart = bin:IsA("BasePart") and bin or (bin:IsA("Model") and (bin.PrimaryPart or bin:FindFirstChildWhichIsA("BasePart")))
		if binPart then
			root.CFrame = binPart.CFrame * CFrame.new(0, 2, 0)
			task.wait(0.3)
		end
	end

	local hoopPos = hoop.Position + Vector3.new(0, 2, 0)
	local rootPos = root.Position
	local toHoop = (hoopPos - rootPos)
	local horizontal = Vector3.new(toHoop.X, 0, toHoop.Z).Unit
	local right = Vector3.new(-horizontal.Z, 0, horizontal.X)
	local aimPos = hoopPos + right * 1.5
	local toAim = (aimPos - rootPos)
	local dist = toAim.Magnitude
	local arc = math.clamp(dist / 40, 0.4, 1.4)
	local dir = (toAim.Unit + Vector3.new(0, arc, 0)).Unit
	local shootRemote = ReplicatedStorage:FindFirstChild("BasketballClass")
	if not shootRemote then return end
	local fire = shootRemote:FindFirstChild("ShootBasketball")
	if not fire then return end
	pcall(function() fire:FireServer(dir, 80) end)
	self._baskets = (self._baskets or 0) + 1
	task.wait(1.5)
end

function Basketball:Stop()
	self.Running = false
end

local Shopping = {}
Shopping.__index = Shopping

function Shopping.new()
	local self = setmetatable({}, Shopping)
	self.Running = false
	self._connections = {}
	return self
end

function Shopping:Start(detector)
	self.Running = true
	task.spawn(function()
		task.wait(3)
		while self.Running do
			self:_doShopping()
			task.wait(0.5)
		end
	end)
end

function Shopping:_findShopAreas()
	local areas = {}
	local keywords = { "shop", "store", "student", "rush", "item", "product", "shelf", "aisle", "display" }
	for _, child in pairs(workspace:GetChildren()) do
		local name = string.lower(child.Name)
		for _, kw in ipairs(keywords) do
			if string.find(name, kw) then
				table.insert(areas, child)
				break
			end
		end
	end
	return areas
end

function Shopping:_findAllInteractables()
	local items = {}
	local areas = self:_findShopAreas()
	local searched = {}

	for _, area in ipairs(areas) do
		searched[area] = true
		for _, desc in pairs(area:GetDescendants()) do
			if desc:IsA("BasePart") then
				if string.find(string.lower(desc.Name), "bottle") then continue end
				local pp = desc:FindFirstChildOfClass("ProximityPrompt")
				local cd = desc:FindFirstChildOfClass("ClickDetector")
				if pp or cd then
					table.insert(items, { part = desc, prompt = pp, click = cd })
				end
			end
		end
	end

	for _, desc in pairs(workspace:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			local parent = desc.Parent
			if parent and parent:IsA("BasePart") then
				local top = parent
				while top.Parent and top.Parent ~= workspace do top = top.Parent end
				if not searched[top] then
					local name = string.lower(parent.Name)
					local fullName = string.lower(parent:GetFullName())
					for _, kw in ipairs({"shop", "store", "item", "product", "shelf", "rush"}) do
						if string.find(name, kw) or string.find(fullName, kw) then
							table.insert(items, { part = parent, prompt = desc, click = parent:FindFirstChildOfClass("ClickDetector") })
							break
						end
					end
				end
			end
		end
	end

	return items
end

function Shopping:_readShoppingListFromGui()
	local names = {}
	for _, gui in pairs(PlayerGui:GetChildren()) do
		if not gui:IsA("ScreenGui") or not gui.Enabled then continue end
		local guiName = string.lower(gui.Name)
		if string.find(guiName, "shop") or string.find(guiName, "store") or string.find(guiName, "rush") or string.find(guiName, "list") then
			for _, desc in pairs(gui:GetDescendants()) do
				if desc:IsA("TextLabel") and desc:IsA("GuiObject") and desc.Visible and desc.Text ~= "" then
					local txt = desc.Text
					if #txt > 1 and #txt < 50 and not string.find(txt, "Time") and not string.find(txt, "Score") then
						table.insert(names, txt)
					end
				end
			end
		end
	end
	return names
end

function Shopping:_fireOnPart(root, item)
	pcall(function() firetouchinterest(root, item.part, 0) end)
	task.wait(0.05)
	pcall(function() firetouchinterest(root, item.part, 1) end)
	if item.prompt then pcall(function() fireproximityprompt(item.prompt) end) end
	if item.click then pcall(function() fireclickdetector(item.click) end) end
end

function Shopping:_clickShopGui()
	for _, gui in pairs(PlayerGui:GetChildren()) do
		if not gui:IsA("ScreenGui") or not gui.Enabled then continue end
		for _, desc in pairs(gui:GetDescendants()) do
			if not desc:IsA("GuiObject") then continue end
			if (desc:IsA("TextButton") or desc:IsA("ImageButton")) and desc.Visible then
				local name = string.lower(desc.Name)
				local txt = desc:IsA("TextButton") and string.lower(desc.Text) or ""
				local parentTxt = ""
					local p = desc.Parent
					while p and p ~= gui do
						parentTxt = parentTxt .. string.lower(p.Name)
						if p:IsA("TextLabel") then parentTxt = parentTxt .. string.lower(p.Text) end
						p = p.Parent
					end
					if string.find(name, "bottle") or string.find(txt, "bottle") or string.find(parentTxt, "bottle") then continue end
					if string.find(name, "buy") or string.find(name, "grab") or string.find(name, "collect")
					or string.find(name, "pick") or string.find(name, "add")
					or string.find(txt, "buy") or string.find(txt, "grab") or string.find(txt, "collect")
					or string.find(txt, "pick up") or string.find(txt, "add") then
					pcall(function() firesignal(desc.MouseButton1Click) end)
				end
			end
		end
	end
end

function Shopping:_fireRemotes()
	for _, remote in pairs(ReplicatedStorage:GetDescendants()) do
		local name = string.lower(remote.Name)
		if remote:IsA("RemoteEvent") and (string.find(name, "shop") or string.find(name, "store") or string.find(name, "buy") or string.find(name, "collect") or string.find(name, "grab") or string.find(name, "item")) then
			pcall(function() remote:FireServer() end)
		end
	end
end

function Shopping:_doShopping()
	local char = LocalPlayer.Character
	if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return end

	local items = self:_findAllInteractables()

	if #items > 0 then
		for _, item in ipairs(items) do
			if not self.Running then return end
			local partName = string.lower(item.part.Name)
			if string.find(partName, "bottle") then continue end
			self:_fireOnPart(root, item)
			task.wait(0.15)
		end
	end

	self:_clickShopGui()
	self:_fireRemotes()
end

function Shopping:Stop()
	self.Running = false
	for _, conn in ipairs(self._connections) do conn:Disconnect() end
	table.clear(self._connections)
end

function Shopping:Stop()
	self.Running = false
	self._neededItems = {}
	for _, conn in ipairs(self._connections) do conn:Disconnect() end
	table.clear(self._connections)
end

local DiamondCollector = {}
DiamondCollector.__index = DiamondCollector

function DiamondCollector.new()
	local self = setmetatable({}, DiamondCollector)
	self.Enabled = false
	self.Running = false
	return self
end

function DiamondCollector:SetEnabled(enabled)
	self.Enabled = enabled
	if enabled and not self.Running then self:_loop() end
end

function DiamondCollector:_isPassingPeriod()
	local rh4 = PlayerGui:FindFirstChild("RH4Classes")
	if not rh4 then return false end
	local ann = rh4:FindFirstChild("AnnouncementFrame")
	if not ann then return false end
	local label = ann:FindFirstChild("CurrentClass")
	if not label then return false end
	return string.find(label.Text, "Passing", 1, true) ~= nil
end

function DiamondCollector:_hasLimit()
	local rh4 = PlayerGui:FindFirstChild("RH4Classes")
	if not rh4 then return true end
	local ann = rh4:FindFirstChild("AnnouncementFrame")
	if not ann then return true end
	local counter = ann:FindFirstChild("MaxDiamondPickUpCounter")
	if not counter then return true end
	if not counter.Visible then return false end
	local label = counter:FindFirstChild("DiamondCounter")
	if not label then return true end
	local cur, max = string.match(label.Text, "(%d+)/(%d+)")
	if cur and max then
		return tonumber(cur) < tonumber(max)
	end
	return true
end

function DiamondCollector:_loop()
	if self.Running then return end
	self.Running = true
	task.spawn(function()
		while self.Enabled do
			local folder = workspace:FindFirstChild("CollectibleDiamonds")
			if folder and #folder:GetChildren() > 0 and self:_hasLimit() then
				self:_collect()
			end
			task.wait(1)
		end
		self.Running = false
	end)
end

function DiamondCollector:_collect()
	local char = LocalPlayer.Character
	if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local folder = workspace:FindFirstChild("CollectibleDiamonds")
	if not folder then return end
	local startPos = root.CFrame
	for _, diamond in pairs(folder:GetChildren()) do
		if not self.Enabled then break end
		if not self:_hasLimit() then break end
		local part = nil
		if diamond:IsA("BasePart") then
			part = diamond
		else
			part = diamond:FindFirstChildWhichIsA("BasePart")
			if not part and diamond:IsA("ObjectValue") and diamond.Value and diamond.Value:IsA("BasePart") then
				part = diamond.Value
			end
		end
		if not part then continue end
		if part.Parent == nil then continue end
		root.CFrame = part.CFrame
		task.wait(0.15)
		pcall(function() firetouchinterest(root, part, 0) end)
		task.wait(0.1)
		pcall(function() firetouchinterest(root, part, 1) end)
		task.wait(0.2)
	end
	if root and root.Parent then
		root.CFrame = startPos
	end
end

local AutoGO = {}
AutoGO.__index = AutoGO

function AutoGO.new()
	local self = setmetatable({}, AutoGO)
	self.Enabled = false
	self.Running = false
	self._clicked = false
	return self
end

function AutoGO:SetEnabled(enabled)
	self.Enabled = enabled
	if enabled and not self.Running then self:_loop() end
end

function AutoGO:_isPassingPeriod()
	local rh4 = PlayerGui:FindFirstChild("RH4Classes")
	if not rh4 then return false end
	local ann = rh4:FindFirstChild("AnnouncementFrame")
	if not ann then return false end
	local label = ann:FindFirstChild("CurrentClass")
	if not label then return false end
	return string.find(label.Text, "Passing", 1, true) ~= nil
end

function AutoGO:_tpToLocker()
	local net = ReplicatedStorage:FindFirstChild("RH4LockerNetwork")
	if not net then return end
	local tp = net:FindFirstChild("TeleportToLocker")
	if not tp then return end
	pcall(function() tp:FireServer() end)
end

function AutoGO:_loop()
	if self.Running then return end
	self.Running = true
	task.spawn(function()
		while self.Enabled do
			local rh4 = PlayerGui:FindFirstChild("RH4Classes")
			if rh4 then
				local annMain = rh4:FindFirstChild("AnnouncementFrame")
				if annMain then
					local slide = annMain:FindFirstChild("AnnouncementSlide")
					local container = slide and slide:FindFirstChild("Container")
					if container then
						local tf = container:FindFirstChild("TeleportFrame")
						local btnVisible = tf and tf.Visible and tf:FindFirstChild("TeleportButton") and tf:FindFirstChild("TeleportButton").Visible
						if btnVisible then
							if not self._clicked then
								self._clicked = true
								if self:_isPassingPeriod() then
									self:_tpToLocker()
									task.wait(3)
								end
								local remote = ReplicatedStorage:FindFirstChild("RH4ScheduleRemote")
								if remote then
									local gc = remote:FindFirstChild("GoClicked")
									if gc then gc:FireServer() end
								end
							end
						else
							self._clicked = false
						end
					end
				end
			end
			task.wait(0.5)
		end
		self.Running = false
	end)
end

local detector = MinigameDetector.new()
local handler = MinigameHandler.new(detector)
local autoGO = AutoGO.new()
local diamondCollector = DiamondCollector.new()

handler:Register("Swim Spinner", SwimSpinner.new())
handler:Register("Telescope", StarGlazing.new())
handler:Register("Study Hall", StudyHall.new())
handler:Register("Fairy Flight", FairyFlight.new())
handler:Register("Computer", ComputerGame.new())
handler:Register("Potionology", Potionology.new())
handler:Register("Shopping", Shopping.new())
handler:Register("English", English.new())
handler:Register("Archery", Archery.new())
handler:Register("Baton Swim", BatonSwim.new())
handler:Register("Homework", HomeworkGame.new())
handler:Register("Basketball", Basketball.new())
handler:Register("Goodnight", Goodnight.new())
handler:Register("Breakfast", Breakfast.new())
handler:Register("Card Match", CardMatch.new())
handler:Start()

local Window = Library:Window({ Name = "Campus 4", Icon = "rbxassetid://7733960981" })

do
	local origSetOpen = Window.SetOpen
	Window.SetOpen = function(self, opening)
		origSetOpen(self, opening)
		if opening then
			task.delay(0.4, function()
				if not Window.IsOpen then return end
				local holder = Library.Holder
				if not holder or not holder.Instance then return end
				for _, desc in ipairs(holder.Instance:GetDescendants()) do
					if not desc:IsA("GuiObject") or not desc.Visible then continue end
					if desc:IsA("TextLabel") or desc:IsA("TextButton") or desc:IsA("TextBox") then
						if desc.TextTransparency > 0.9 and desc.Text ~= "" then
							desc.TextTransparency = 0
						end
					elseif desc:IsA("ImageLabel") or desc:IsA("ImageButton") then
						if desc.ImageTransparency > 0.9 and desc.Image ~= "" then
							desc.ImageTransparency = 0
						end
					end
				end
			end)
		end
	end
end

local MainTab = Window:Tab({ Name = "Main", Icon = "home" })

local StatusSub = MainTab:SubSection({ Name = "Status", Default = true, OneColumn = true })
local StatusSec = StatusSub:Section({ Name = "Class Info" })

local statusParagraph = StatusSec:Paragraph({ Title = "Current Class", Content = "No class detected" })

detector:OnMinigameChanged(function(current)
	if current then
		statusParagraph:SetContent("Active: " .. current)
	else
		statusParagraph:SetContent("No class detected")
	end
end)

local GeneralSub = MainTab:SubSection({ Name = "General", Default = true, OneColumn = true })
local GeneralSec = GeneralSub:Section({ Name = "Toggles" })

GeneralSec:Toggle({
	Name = "Auto GO",
	Flag = "AutoGO",
	Default = false,
	Callback = function(Value)
		autoGO:SetEnabled(Value)
	end,
})

GeneralSec:Toggle({
	Name = "Auto Diamonds",
	Flag = "AutoDiamonds",
	Default = false,
	Callback = function(Value)
		diamondCollector:SetEnabled(Value)
	end,
})

GeneralSec:Toggle({
	Name = "Speed Boost",
	Flag = "SpeedBoost",
	Default = false,
	Callback = function(Value)
		local char = LocalPlayer.Character
		if char then
			local humanoid = char:FindFirstChildOfClass("Humanoid")
			if humanoid then humanoid.WalkSpeed = Value and 32 or 16 end
		end
	end,
})

GeneralSec:Toggle({
	Name = "Jump Boost",
	Flag = "JumpBoost",
	Default = false,
	Callback = function(Value)
		local char = LocalPlayer.Character
		if char then
			local humanoid = char:FindFirstChildOfClass("Humanoid")
			if humanoid then humanoid.JumpPower = Value and 100 or 50 end
		end
	end,
})

local function antiAfkCallback(state)
	if state then
		if _G._antiAfkConn then pcall(function() _G._antiAfkConn:Disconnect() end) end
		_G._antiAfkConn = LocalPlayer.Idled:Connect(function()
			pcall(function() VirtualUser:CaptureController() end)
			pcall(function() VirtualUser:ClickButton2(Vector2.new()) end)
		end)
	else
		if _G._antiAfkConn then
			pcall(function() _G._antiAfkConn:Disconnect() end)
			_G._antiAfkConn = nil
		end
	end
end

GeneralSec:Toggle({
	Name = "Anti-AFK",
	Flag = "AntiAFK",
	Default = true,
	Callback = antiAfkCallback,
})
antiAfkCallback(true)

local function findLowestServer()
	local placeId = game.PlaceId
	local cursor = ""
	local bestServer = nil
	local bestPlayers = math.huge
	for page = 1, 5 do
		local ok, result = pcall(function()
			local url = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?sortOrder=Asc&limit=100"
			if cursor ~= "" then url = url .. "&cursor=" .. cursor end
			return game:HttpGet(url)
		end)
		if not ok or not result then break end
		local data = HttpService:JSONDecode(result)
		if not data or not data.data then break end
		for _, server in pairs(data.data) do
			if server.playing and server.playing < bestPlayers and server.id ~= game.JobId then
				bestPlayers = server.playing
				bestServer = server.id
			end
		end
		cursor = data.nextPageCursor or ""
		if cursor == "" then break end
	end
	return bestServer, bestPlayers
end

local REINJECT_SCRIPT = 'loadstring(game:HttpGet("https://raw.githubusercontent.com/LouUwU/RH/main/Campus4.lua"))()'

local function doServerHop(bestServer)
	pcall(function()
		if queue_on_teleport then
			queue_on_teleport(REINJECT_SCRIPT)
		elseif queueonteleport then
			queueonteleport(REINJECT_SCRIPT)
		end
	end)
	pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, bestServer) end)
end

local function isPlayTime()
	local t = Lighting.ClockTime
	return t >= 8 and t < 17
end

local hopBtn
hopBtn = GeneralSec:Button({
	Name = "Server Hop (Lowest)",
	Callback = function()
		if hopBtn then hopBtn:SetText("Finding server...") end
		task.spawn(function()
			local bestServer, bestPlayers = findLowestServer()
			if bestServer then
				if hopBtn then hopBtn:SetText("Joining (" .. bestPlayers .. " players)...") end
				doServerHop(bestServer)
			else
				if hopBtn then hopBtn:SetText("No server found") end
				task.wait(2)
				if hopBtn then hopBtn:SetText("Server Hop (Lowest)") end
			end
		end)
	end,
})

local _autoHopEnabled = false
GeneralSec:Slider({
	Name = "Auto Hop at X Players",
	Flag = "AutoHopThreshold",
	Min = 0,
	Max = 10,
	Default = 0,
	Suffix = " players",
	Callback = function(v)
		_autoHopEnabled = v > 0
	end,
})

task.spawn(function()
	task.wait(10)
	while Library and not Library.Unloaded do
		task.wait(15)
		if not _autoHopEnabled then continue end
		local threshold = Library.Flags.AutoHopThreshold or 0
		if threshold <= 0 then continue end
		local playerCount = #Players:GetPlayers() - 1
		if playerCount >= threshold then
			local bestServer, bestPlayers = findLowestServer()
			if bestServer and bestPlayers < playerCount then
				Library:Notification({ Name = "Campus 4", Description = "Auto hopping (" .. playerCount .. " players here, " .. bestPlayers .. " there)...", Icon = "arrow-right", Duration = 3 })
				task.wait(2)
				doServerHop(bestServer)
			end
		end
	end
end)

local _timeHopEnabled = false
GeneralSec:Toggle({
	Name = "Time Hop (8AM-5PM)",
	Flag = "TimeHop",
	Default = false,
	Callback = function(v)
		_timeHopEnabled = v
	end,
})

task.spawn(function()
	task.wait(5)
	while Library and not Library.Unloaded do
		task.wait(10)
		if not _timeHopEnabled then continue end
		if not isPlayTime() then
			Library:Notification({ Name = "Campus 4", Description = "Outside play time, finding server...", Icon = "clock", Duration = 3 })
			task.wait(1)
			local bestServer
			for attempt = 1, 3 do
				bestServer = findLowestServer()
				if bestServer then break end
				task.wait(3)
			end
			if bestServer then
				Library:Notification({ Name = "Campus 4", Description = "Hopping to lowest server...", Icon = "clock", Duration = 3 })
				task.wait(1)
				doServerHop(bestServer)
			else
				Library:Notification({ Name = "Campus 4", Description = "No server found, retrying next cycle", Icon = "clock", Duration = 3 })
			end
		end
	end
end)

task.spawn(function()
	task.wait(5)
	if not isPlayTime() then
		for attempt = 1, 3 do
			local bestServer = findLowestServer()
			if bestServer then
				Library:Notification({ Name = "Campus 4", Description = "Injected outside play time, hopping...", Icon = "clock", Duration = 3 })
				task.wait(1)
				doServerHop(bestServer)
				return
			end
			task.wait(3)
		end
		Library:Notification({ Name = "Campus 4", Description = "Could not find server to hop to", Icon = "clock", Duration = 3 })
	end
end)

task.spawn(function()
	task.wait(5)
	local current = detector:GetCurrentMinigame()
	if current then
		for name, enabled in pairs(handler.Enabled) do
			if enabled and name == current and handler.Handlers[name] then
				handler:_startHandler(name)
				break
			end
		end
	end
end)

local MinigameTab = Window:Tab({ Name = "Minigames", Icon = "gamepad-2" })
local MiniSub = MinigameTab:SubSection({ Name = "Auto Minigames", Default = true, OneColumn = true })
local MiniSec = MiniSub:Section({ Name = "Classes" })

MiniSec:Toggle({ Name = "Swim Spinner", Flag = "SwimSpinner", Default = false, Callback = function(v) handler:SetEnabled("Swim Spinner", v) end })
MiniSec:Toggle({ Name = "Star Glazing", Flag = "StarGlazing", Default = false, Callback = function(v) handler:SetEnabled("Telescope", v) end })
MiniSec:Toggle({ Name = "Study Hall", Flag = "StudyHall", Default = false, Callback = function(v) handler:SetEnabled("Study Hall", v) end })
MiniSec:Toggle({ Name = "Fairy Flight", Flag = "FairyFlight", Default = false, Callback = function(v) handler:SetEnabled("Fairy Flight", v) end })
MiniSec:Toggle({ Name = "Computer", Flag = "Computer", Default = false, Callback = function(v) handler:SetEnabled("Computer", v) end })
MiniSec:Toggle({ Name = "Potionology", Flag = "Potionology", Default = false, Callback = function(v) handler:SetEnabled("Potionology", v) end })
MiniSec:Toggle({ Name = "Shopping", Flag = "Shopping", Default = false, Callback = function(v) handler:SetEnabled("Shopping", v) end })
MiniSec:Toggle({ Name = "English", Flag = "English", Default = false, Callback = function(v) handler:SetEnabled("English", v) end })
MiniSec:Toggle({ Name = "Archery", Flag = "Archery", Default = false, Callback = function(v) handler:SetEnabled("Archery", v) end })
MiniSec:Toggle({ Name = "Baton Swim", Flag = "BatonSwim", Default = false, Callback = function(v) handler:SetEnabled("Baton Swim", v) end })
MiniSec:Toggle({ Name = "Homework", Flag = "Homework", Default = false, Callback = function(v) handler:SetEnabled("Homework", v) end })
MiniSec:Toggle({ Name = "Basketball", Flag = "Basketball", Default = false, Callback = function(v) handler:SetEnabled("Basketball", v) end })
MiniSec:Toggle({ Name = "Goodnight", Flag = "Goodnight", Default = false, Callback = function(v) handler:SetEnabled("Goodnight", v) end })
MiniSec:Toggle({ Name = "Breakfast", Flag = "Breakfast", Default = false, Callback = function(v) handler:SetEnabled("Breakfast", v) end })
MiniSec:Toggle({ Name = "Card Match", Flag = "CardMatch", Default = false, Callback = function(v) handler:SetEnabled("Card Match", v) end })

GeneralSec:Button({
	Name = "Unload Script",
	Callback = function()
		Library:Unload()
	end,
})

local ConfigTab = Window:Tab({ Name = "Settings", Icon = "settings" })
local ConfigSub = ConfigTab:SubSection({ Name = "Configs", Default = true, OneColumn = true })
local ConfigSec = ConfigSub:Section({ Name = "Config Manager" })

local autoLoadToggle
local configListParagraph

local function getConfigList()
	local list = {}
	pcall(function()
		if listfiles then
			for _, f in ipairs(listfiles(CONFIG_FOLDER)) do
				local name = string.match(f, "([^/\\]+)%.json$")
				if name then table.insert(list, name) end
			end
		end
	end)
	return list
end

local function refreshConfigList()
	if not configListParagraph then return end
	local list = getConfigList()
	if #list == 0 then
		configListParagraph:SetContent("No saved configs")
	else
		configListParagraph:SetContent(table.concat(list, ", "))
	end
end

ConfigSec:Textbox({
	Name = "Config Name",
	Placeholder = "my_config",
	Flag = "ConfigName",
	NoDivider = true,
	Callback = function() end,
})

ConfigSec:Button({
	Name = "Save Config",
	Callback = function()
		local name = Library.Flags.ConfigName
		if not name or name == "" then name = "default" end
		pcall(function()
			if not isfolder(CONFIG_FOLDER) then makefolder(CONFIG_FOLDER) end
			writefile(CONFIG_FOLDER .. "/" .. name .. ".json", Library:GetConfig())
		end)
		Library:Notification({ Name = "Campus 4", Description = "Saved: " .. name, Icon = "check", Duration = 3 })
		refreshConfigList()
	end,
})

ConfigSec:Textbox({
	Name = "Load Name",
	Placeholder = "my_config",
	Flag = "ConfigLoadName",
	NoDivider = true,
	Callback = function() end,
})

ConfigSec:Button({
	Name = "Load Config",
	Callback = function()
		local name = Library.Flags.ConfigLoadName
		if not name or name == "" then name = "default" end
		local path = CONFIG_FOLDER .. "/" .. name .. ".json"
		pcall(function()
			if isfile(path) then
				Library:LoadConfig(readfile(path))
				Library:Notification({ Name = "Campus 4", Description = "Loaded: " .. name, Icon = "check", Duration = 3 })
			else
				Library:Notification({ Name = "Campus 4", Description = "Not found: " .. name, Icon = "alert-triangle", Duration = 3 })
			end
		end)
	end,
})

autoLoadToggle = ConfigSec:Toggle({
	Name = "Auto Load on Start",
	Flag = "AutoLoadConfig",
	Default = true,
	Callback = function() end,
})

ConfigSec:Button({
	Name = "Delete Config",
	Callback = function()
		local name = Library.Flags.ConfigLoadName
		if not name or name == "" then return end
		local path = CONFIG_FOLDER .. "/" .. name .. ".json"
		pcall(function()
			if isfile(path) then
				delfile(path)
				Library:Notification({ Name = "Campus 4", Description = "Deleted: " .. name, Icon = "trash", Duration = 3 })
			end
		end)
		refreshConfigList()
	end,
})

configListParagraph = ConfigSec:Paragraph({ Title = "Saved Configs", Content = "Loading..." })
refreshConfigList()

pcall(function()
	if isfile(CONFIG_FILE) then
		local raw = readfile(CONFIG_FILE)
		local data = HttpService:JSONDecode(raw)
		if data and data.AutoLoadConfig ~= false then
			Library:LoadConfig(raw)
		end
	end
end)

task.spawn(function()
	while Library and not Library.Unloaded do
		task.wait(30)
		saveConfig()
	end
end)

local statusGui = Instance.new("ScreenGui")
statusGui.Name = "Campus4Status"
statusGui.ResetOnSpawn = false
statusGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
statusGui.IgnoreGuiInset = true
statusGui.Parent = PlayerGui

local statusFrame = Instance.new("Frame")
statusFrame.Name = "StatusFrame"
statusFrame.AnchorPoint = Vector2.new(1, 1)
statusFrame.Position = UDim2.new(1, -10, 1, -10)
statusFrame.Size = UDim2.fromOffset(180, 110)
statusFrame.BackgroundColor3 = Color3.fromRGB(19, 19, 20)
statusFrame.BackgroundTransparency = 0.05
statusFrame.BorderSizePixel = 0
statusFrame.Parent = statusGui

local statusCorner = Instance.new("UICorner")
statusCorner.CornerRadius = UDim.new(0, 6)
statusCorner.Parent = statusFrame

local statusStroke = Instance.new("UIStroke")
statusStroke.Color = Color3.fromRGB(29, 29, 37)
statusStroke.Thickness = 1
statusStroke.Parent = statusFrame

local headerFrame = Instance.new("Frame")
headerFrame.Name = "Header"
headerFrame.Size = UDim2.new(1, 0, 0, 22)
headerFrame.BackgroundColor3 = Color3.fromRGB(23, 23, 26)
headerFrame.BorderSizePixel = 0
headerFrame.Parent = statusFrame

local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 6)
headerCorner.Parent = headerFrame

local headerLabel = Instance.new("TextLabel")
headerLabel.Size = UDim2.new(1, -12, 1, 0)
headerLabel.Position = UDim2.fromOffset(6, 0)
headerLabel.BackgroundTransparency = 1
headerLabel.Text = "Campus 4"
headerLabel.TextColor3 = Color3.fromRGB(134, 134, 255)
headerLabel.TextSize = 11
headerLabel.Font = Enum.Font.GothamBold
headerLabel.TextXAlignment = Enum.TextXAlignment.Left
headerLabel.Parent = headerFrame

local contentFrame = Instance.new("Frame")
contentFrame.Name = "Content"
contentFrame.Size = UDim2.new(1, 0, 1, -24)
contentFrame.Position = UDim2.fromOffset(0, 24)
contentFrame.BackgroundTransparency = 1
contentFrame.Parent = statusFrame

local statusPad = Instance.new("UIPadding")
statusPad.PaddingLeft = UDim.new(0, 8)
statusPad.PaddingRight = UDim.new(0, 8)
statusPad.PaddingTop = UDim.new(0, 4)
statusPad.PaddingBottom = UDim.new(0, 4)
statusPad.Parent = contentFrame

local statusList = Instance.new("UIListLayout")
statusList.SortOrder = Enum.SortOrder.LayoutOrder
statusList.Padding = UDim.new(0, 2)
statusList.Parent = contentFrame

local function makeStatusLabel(name, order, text, dim)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = UDim2.new(1, 0, 0, 16)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = dim and Color3.fromRGB(84, 86, 101) or Color3.fromRGB(255, 255, 255)
	label.TextSize = 11
	label.Font = Enum.Font.GothamMedium
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.LayoutOrder = order
	label.Parent = contentFrame
	return label
end

local afkStartTime = os.time()
local lblAfk = makeStatusLabel("AFK", 1, "AFK: 0m 0s", false)
local lblClass = makeStatusLabel("Class", 2, "Class: None", true)
local lblHandler = makeStatusLabel("Handler", 3, "Handler: None", true)
local lblDiamonds = makeStatusLabel("Diamonds", 4, "Diamonds: OFF", true)

local cWhite = Color3.fromRGB(255, 255, 255)
local cDim = Color3.fromRGB(84, 86, 101)
local cAccent = Color3.fromRGB(134, 134, 255)

detector:OnMinigameChanged(function(current)
	if current then
		lblClass.Text = "Class: " .. current
		lblClass.TextColor3 = cAccent
	else
		lblClass.Text = "Class: None"
		lblClass.TextColor3 = cDim
	end
end)

task.spawn(function()
	while statusGui.Parent do
		local elapsed = os.time() - afkStartTime
		local hours = math.floor(elapsed / 3600)
		local mins = math.floor((elapsed % 3600) / 60)
		local secs = elapsed % 60
		if hours > 0 then
			lblAfk.Text = string.format("AFK: %dh %dm %ds", hours, mins, secs)
		else
			lblAfk.Text = string.format("AFK: %dm %ds", mins, secs)
		end
		if handler.ActiveHandler then
			lblHandler.Text = "Handler: " .. handler.ActiveHandler.name
			lblHandler.TextColor3 = cAccent
		else
			lblHandler.Text = "Handler: Idle"
			lblHandler.TextColor3 = cDim
		end
		local dOn = diamondCollector.Enabled
		lblDiamonds.Text = "Diamonds: " .. (dOn and "ON" or "OFF")
		lblDiamonds.TextColor3 = dOn and cAccent or cDim
		task.wait(1)
	end
end)

local origUnload = Library.Unload
Library.Unload = function(...)
	saveConfig()
	handler:_stopCurrent()
	for _, h in pairs(handler.Handlers) do
		if h.Stop then pcall(h.Stop, h) end
	end
	autoGO:SetEnabled(false)
	diamondCollector:SetEnabled(false)
	detector:Destroy()
	if _G._antiAfkConn then pcall(function() _G._antiAfkConn:Disconnect() end) _G._antiAfkConn = nil end
	for _, c in pairs(getconnections(LocalPlayer.Idled)) do pcall(function() c:Disable() end) end
	pcall(function() statusGui:Destroy() end)
	return origUnload(...)
end
