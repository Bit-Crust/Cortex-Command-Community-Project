local function setToAutoAttachIfAppropriate(self)
	local rootParent = self:GetRootParent();
	if IsAHuman(rootParent) and not ToAHuman(rootParent):IsPlayerControlled() and not IsHDFirearm(self:GetParent()) then
		self:SetNumberValue("AttachToAppropriateFirearm", 1);
	end
end

local function attachToAppropriateHDFirearm(self)
	local parent = self:GetRootParent();
	
	if IsAHuman(parent) then
		parent = ToAHuman(parent);
		for device in parent.Inventory do
			if device.ModuleName == self.ModuleName and IsHDFirearm(device) and not ToHDFirearm(device):IsOneHanded() then
				device = ToHDFirearm(device);
				
				local canAttachCombatShield = true;
				for attachable in device.Attachables do
					if attachable:GetModuleAndPresetName() == "Coalition.rte/Combat Shield" then
						canAttachCombatShield = false;
					end
				end
				
				if canAttachCombatShield then
					self.Frame = 1;
					device:AddAttachable(self:GetParent():RemoveAttachable(self.UniqueID, false, false), Vector(math.floor(device.MuzzleOffset.X * 0.5) - 2, device.MuzzleOffset.Y));
					parent:EquipNamedDevice(device.ModuleName, device.PresetName, true);
					return;
				end
			end
		end
		if parent:IsPlayerControlled() then
			CreateSoundContainer("Error", "Base.rte"):Play(self.Pos, parent:GetController().Player);
		end
	end
end

local function detachFromHDFirearm(self)
	local parent = ToAHuman(self:GetRootParent());
	self.Frame = 0;
	parent:AddInventoryItem(self:GetParent():RemoveAttachable(self.UniqueID, false, false));
end

function Create(self)
	self.setToAutoAttachIfAppropriate = setToAutoAttachIfAppropriate;
	self.attachToAppropriateHDFirearm = attachToAppropriateHDFirearm;

	self:setToAutoAttachIfAppropriate();
end

function Update(self)
	if self:NumberValueExists("AttachToAppropriateFirearm") then
		self:RemoveNumberValue("AttachToAppropriateFirearm");
		self:attachToAppropriateHDFirearm();
	end
end

function OnAttach(self, newParent)
	self:setToAutoAttachIfAppropriate();
end

function WhilePieMenuOpen(self, pieMenu)
	for pieSlice in pieMenu.PieSlices do
		if pieSlice.PresetName == "Coalition Shield Toggle PieSlice" and ToMovableObject(pieSlice.OriginalSource).UniqueID == self.UniqueID then
			pieSlice.Description = IsHDFirearm(self:GetParent()) and "Detach" or "Attach";
		end
	end
end

function CoalitionShieldToggle(pieMenuOwner, pieMenu, pieSlice)
	local shield = ToHeldDevice(MovableMan:FindObjectByUniqueID(ToMovableObject(pieSlice.OriginalSource).UniqueID));
	if IsHDFirearm(shield:GetParent()) then
		detachFromHDFirearm(shield);
	else
		attachToAppropriateHDFirearm(shield);
	end
end
