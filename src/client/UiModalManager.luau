--!strict

local UserInputService = game:GetService("UserInputService")

local UiModalManager = {}
local panels: { [string]: GuiObject } = {}

function UiModalManager.Register(name: string, panel: GuiObject)
	panels[name] = panel
end

function UiModalManager.CloseAll()
	for _, panel in panels do
		panel.Visible = false
	end
end

function UiModalManager.IsOpen(name: string): boolean
	local panel = panels[name]
	return panel ~= nil and panel.Visible
end

function UiModalManager.Open(name: string)
	local target = panels[name]
	if not target then
		return
	end
	for panelName, panel in panels do
		panel.Visible = (panelName == name)
	end
end

function UiModalManager.Toggle(name: string): boolean
	local target = panels[name]
	if not target then
		return false
	end
	if target.Visible then
		target.Visible = false
		return false
	end
	UiModalManager.Open(name)
	return true
end

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape then
		UiModalManager.CloseAll()
	end
end)

return UiModalManager
