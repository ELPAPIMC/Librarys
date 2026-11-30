-- Ejemplo sencillo de NovaUI (cambia USUARIO/REPO por los tuyos)
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/ELPAPIMC/Librarys/refs/heads/main/FlingIU.lua"))()

local Window = Library:CreateWindow({
	Title = "Mi Hub",
	SubTitle = "v1.0",
	Icon = "zap",
	Theme = "Nova",          -- Nova | Terminal | Ocean | Crimson | Emerald | Light
	Keybind = Enum.KeyCode.RightShift,
	Splash = true,
})

local Main = Window:AddTab({Title = "Main", Icon = "house", Group = "Main"})

local Combat = Main:AddSection({Title = "Combat", Description = "Opciones principales", Side = "Left"})
Combat:AddToggle({Title = "Auto Click", Flag = "AutoClick", Callback = function(v) print("AutoClick:", v) end})
Combat:AddSlider({Title = "Radio", Flag = "Radius", Min = 10, Max = 200, Default = 72, Suffix = " st"})
Combat:AddDropdown({Title = "Prioridad", Flag = "Priority", Options = {"Closest", "Farthest", "LowestHealth"}, Default = "Closest"})
Combat:AddKeybind({Title = "Atajo", Flag = "Bind", Default = Enum.KeyCode.E, Mode = "Toggle", Callback = function(state) print("Bind:", state) end})
Combat:AddColorPicker({Title = "Color", Flag = "Color", Default = Color3.fromRGB(139, 92, 246)})
Combat:AddButton({Title = "Probar notificacion", Variant = "primary", Callback = function()
	Library:Notify({Title = "Hola", Content = "Todo funciona", Type = "success", Duration = 3})
end})

local Farm = Main:AddSection({Title = "Farm", Side = "Right"})
Farm:AddAutomatedToggle({
	Title = "Auto Farm", Icon = "sword", Flag = "AutoFarm", Interval = 0.1,
	Target = {Search = {Name = "Enemy", NameMode = "Partial", Folder = workspace, Priority = "Closest", MaxDistance = 500}},
	Movement = {Mode = "Tween", Speed = 80, Offset = Vector3.new(0, 5, 0), LookAt = true, AvoidVoid = true},
	Actions = {{Type = "Click"}},
	OnNoTargets = "Wait",
	Stop = {Health = 0.2},
})

Window:CreateSettingsTab() -- tema, escala, configs y descargar
Library:Notify({Title = "NovaUI", Content = "Listo. Presiona RightShift para abrir/cerrar."})
