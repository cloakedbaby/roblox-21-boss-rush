--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetRegistry = {}

local function getSubfolder(subfolderName: string): Folder?
	local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
	if not assetsFolder then
		return nil
	end
	local sub = assetsFolder:FindFirstChild(subfolderName)
	if sub and sub:IsA("Folder") then
		return sub
	end
	return nil
end

local function prepareClone(source: Instance): Model?
	local model: Model
	if source:IsA("Model") then
		model = source:Clone()
	elseif source:IsA("BasePart") then
		model = Instance.new("Model")
		model.Name = source.Name
		local partClone = source:Clone()
		partClone.Parent = model
		model.PrimaryPart = partClone
	else
		return nil
	end

	local largestPart: BasePart? = model.PrimaryPart
	local largestVolume = -1

	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			desc.Massless = true
			desc.Anchored = true

			local vol = desc.Size.X * desc.Size.Y * desc.Size.Z
			if not largestPart or vol > largestVolume then
				largestPart = desc
				largestVolume = vol
			end
		end
	end

	if not model.PrimaryPart and largestPart then
		model.PrimaryPart = largestPart
	end

	return model
end

function AssetRegistry.CloneBossAsset(key: string, targetHeight: number): Model?
	local folder = getSubfolder("Bosses")
	if not folder then
		return nil
	end
	local template = folder:FindFirstChild(key)
	if not template then
		return nil
	end

	local model = prepareClone(template)
	if not model then
		return nil
	end

	local _, size = model:GetBoundingBox()
	if size.Y > 0.001 and targetHeight > 0 then
		local ratio = targetHeight / size.Y
		model:ScaleTo(model:GetScale() * ratio)
	end

	model:PivotTo(CFrame.new())
	return model
end

function AssetRegistry.CloneEggAsset(key: string, targetScale: number): Model?
	local folder = getSubfolder("Eggs")
	if not folder then
		return nil
	end
	local template = folder:FindFirstChild(key)
	if not template then
		return nil
	end

	local model = prepareClone(template)
	if not model then
		return nil
	end

	if targetScale > 0 then
		model:ScaleTo(model:GetScale() * targetScale)
	end
	model:PivotTo(CFrame.new())
	return model
end

function AssetRegistry.CloneAnimalAsset(key: string, targetScale: number): Model?
	local folder = getSubfolder("Animals")
	if not folder then
		return nil
	end
	local template = folder:FindFirstChild(key)
	if not template then
		return nil
	end

	local model = prepareClone(template)
	if not model then
		return nil
	end

	if targetScale > 0 then
		model:ScaleTo(model:GetScale() * targetScale)
	end
	model:PivotTo(CFrame.new())
	return model
end

function AssetRegistry.CloneGunAsset(gunId: string): Model?
	local folder = getSubfolder("Guns")
	if not folder then
		return nil
	end
	local template = folder:FindFirstChild(gunId)
	if not template then
		return nil
	end

	local model = prepareClone(template)
	if not model then
		return nil
	end

	model:PivotTo(CFrame.new())
	return model
end

return AssetRegistry
