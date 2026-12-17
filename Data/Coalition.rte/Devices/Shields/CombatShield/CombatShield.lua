local function getFirearmOptions(self, holder)
	local firearms = {};
	for item in holder.Inventory do
		if item.ModuleName == self.ModuleName and IsHDFirearm(item) and not ToHDFirearm(item):IsOneHanded() then
			local hasCombatShield = false;
			for attachable in ToHDFirearm(item).Attachables do
				if attachable:GetModuleAndPresetName() == "Coalition.rte/Combat Shield" then
					hasCombatShield = true;
				end
			end
			if not hasCombatShield then
				table.insert(firearms, ToHDFirearm(item));
			end
		end
	end
	--The next two firearms, and the previous one, which is the last in the inventory
	return {firearms[1], firearms[2], #firearms > 2 and firearms[#firearms] or nil};
end

local function autoAttachIfAppropriate(self)
	local holder = self:GetRootParent();
	if IsAHuman(holder) and not ToAHuman(holder):IsPlayerControlled() and not IsHDFirearm(self:GetParent()) then
		local firearm = getFirearmOptions(self, ToAHuman(holder))[1];
		if firearm then
			self:SetNumberValue("AttachToFirearm", firearm.UniqueID);
			self:RequestSyncedUpdate();
		end
	end
end

local function attachToFirearm(self, firearmID)
	local holder = ToAHuman(self:GetRootParent());
	local firearm;
	for _, option in ipairs(getFirearmOptions(self, holder)) do
		if option.UniqueID == firearmID then
			firearm = option;
		end
	end
	if not firearm then
		return;
	end

	self.Frame = 1;
	firearm:AddAttachable(self:GetParent():RemoveAttachable(self.UniqueID, false, false), Vector(math.floor(firearm.MuzzleOffset.X * 0.5) - 2, firearm.MuzzleOffset.Y));

	--Devices can only be equipped by name, which takes the first one, so this one has to come before any others like it
	local firstIndex, firearmIndex;
	local index = 0;
	for item in holder.Inventory do
		if not firstIndex and item:GetModuleAndPresetName() == firearm:GetModuleAndPresetName() then
			firstIndex = index;
		end
		if item.UniqueID == firearmID then
			firearmIndex = index;
		end
		index = index + 1;
	end
	if firstIndex ~= firearmIndex then
		holder:SwapInventoryItemsByIndex(firstIndex, firearmIndex);
	end
	holder:EquipNamedDevice(firearm.ModuleName, firearm.PresetName, true);
end

local function detachFromFirearm(self)
	local holder = ToAHuman(self:GetRootParent());
	self.Frame = 0;
	holder:AddInventoryItem(self:GetParent():RemoveAttachable(self.UniqueID, false, false));
end

function Create(self)
	self.autoAttachIfAppropriate = autoAttachIfAppropriate;
	self.getFirearmOptions = getFirearmOptions;
	self.attachToFirearm = attachToFirearm;
	self.detachFromFirearm = detachFromFirearm;
	self.waitForPieMenuToReopen = false;
	self.pieMenuTimer = Timer();

	self:autoAttachIfAppropriate();
end

function OnAttach(self, newParent)
	self.shownSlice = nil;
	self:autoAttachIfAppropriate();
end

function SyncedUpdate(self)
	--Attaching and detaching removes the pie slice, so it can't be done by the slice's own function
	local onFirearm = IsHDFirearm(self:GetParent());
	if self:NumberValueExists("AttachToFirearm") then
		local firearmID = self:GetNumberValue("AttachToFirearm");
		self:RemoveNumberValue("AttachToFirearm");
		if not onFirearm and IsAHuman(self:GetRootParent()) then
			self:attachToFirearm(firearmID);
			self.waitForPieMenuToReopen = true;
		end
	elseif self:NumberValueExists("DetachFromFirearm") then
		self:RemoveNumberValue("DetachFromFirearm");
		if onFirearm and IsAHuman(self:GetRootParent()) then
			self:detachFromFirearm();
			self.waitForPieMenuToReopen = true;
		end
	end
end

function WhilePieMenuOpen(self, pieMenu)
	--Clicking a slice leaves the opposite one under the cursor, and letting go of the pie menu button would activate it, so it's disabled until the menu is opened again
	if self.pieMenuTimer:IsPastSimMS(50) then
		self.waitForPieMenuToReopen = false;
	end
	self.pieMenuTimer:Reset();

	local currentSlice;
	for pieSlice in pieMenu.PieSlices do
		if string.find(pieSlice.PresetName, "^Coalition Shield") and ToMovableObject(pieSlice.OriginalSource).UniqueID == self.UniqueID then
			currentSlice = pieSlice;
		end
	end
	if not currentSlice then
		return;
	end

	local onFirearm = IsHDFirearm(self:GetParent());
	local firearms = onFirearm and {} or self:getFirearmOptions(pieMenu.Owner);
	local sliceName = onFirearm and "Coalition Shield Detach" or (#firearms > 1 and "Coalition Shield Attach Selector" or "Coalition Shield Attach");
	local shownSlice = tostring(self.waitForPieMenuToReopen);
	for _, firearm in ipairs(firearms) do
		shownSlice = shownSlice .. " " .. firearm.UniqueID;
	end

	if currentSlice.PresetName ~= sliceName or self.shownSlice ~= shownSlice then
		local newSlice = CreatePieSlice(sliceName, "Coalition.rte");
		if #firearms > 1 then
			for i = 1, 3 do
				local optionName = "Coalition Shield Attach Option " .. i;
				if firearms[i] then
					newSlice.SubPieMenu:GetFirstPieSliceByPresetName(optionName).Description = "Attach to " .. firearms[i].PresetName;
				else
					newSlice.SubPieMenu:RemovePieSlicesByPresetName(optionName);
				end
			end
		end
		newSlice.Enabled = (onFirearm or #firearms > 0) and not self.waitForPieMenuToReopen;
		pieMenu:ReplacePieSlice(currentSlice, newSlice);
		self.shownSlice = shownSlice;
	end
end

function CoalitionShieldAttach(pieMenuOwner, pieMenu, pieSlice)
	local option = 1;
	local shieldSlice = pieSlice;
	if pieMenu:IsSubPieMenu() then
		--The original source of slices in a sub pie menu is the menu itself, so look for the slice that opened it
		option = tonumber(string.match(pieSlice.PresetName, "%d+$"));
		for ownerSlice in pieMenuOwner.PieMenu.PieSlices do
			if ownerSlice.PresetName == "Coalition Shield Attach Selector" and ownerSlice.SubPieMenu:IsEnabled() then
				shieldSlice = ownerSlice;
			end
		end
	end

	local shield = ToHeldDevice(MovableMan:FindObjectByUniqueID(ToMovableObject(shieldSlice.OriginalSource).UniqueID));
	local firearm = getFirearmOptions(shield, pieMenuOwner)[option];
	if firearm then
		shield:SetNumberValue("AttachToFirearm", firearm.UniqueID);
		shield:RequestSyncedUpdate();
	end
end

function CoalitionShieldDetach(pieMenuOwner, pieMenu, pieSlice)
	local shield = ToHeldDevice(MovableMan:FindObjectByUniqueID(ToMovableObject(pieSlice.OriginalSource).UniqueID));
	shield:SetNumberValue("DetachFromFirearm", 1);
	shield:RequestSyncedUpdate();
end
