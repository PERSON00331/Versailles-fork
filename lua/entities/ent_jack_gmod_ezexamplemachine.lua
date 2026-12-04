AddCSLuaFile()
-- this will be used for machine bases so we can learn how they works and so person can also use them
ENT.Type = "anim"
ENT.PrintName = "EZ Example Machine"
ENT.Author = "JMod"
ENT.Category = "JMod - EZ Machines"
ENT.Spawnable = false
ENT.AdminSpawnable = false
ENT.Base = "ent_jack_gmod_ezmachine_base"
ENT.Model = "models/props_lab/reciever01d.mdl"
ENT.Mass = 100
ENT.EZupgradable = true
ENT.EZconsumes = {
	JMod.EZ_RESOURCE_TYPES.BASICPARTS,
	JMod.EZ_RESOURCE_TYPES.POWER
}

ENT.StaticPerfSpecs = {
	MaxDurability = 100,
	MaxElectricity = 100,
	Armor = 1
}

ENT.DynamicPerfSpecs = {}

ENT.CycleTime = 30
ENT.CycleResources = {
	Inputs = {},
	Outputs = {}
}

for ResourceType in pairs(ENT.CycleResources.Inputs) do
	if not table.HasValue(ENT.EZconsumes, ResourceType) then
		table.insert(ENT.EZconsumes, ResourceType)
	end
end

function ENT:CustomSetupDataTables()
	self:NetworkVar("Float", 1, "Progress")
end

if SERVER then
	function ENT:CustomInit()
		self.NextUseTime = 0
		self:SetProgress(0)
		self.CycleInputAmounts = {}
		self.CycleRunning = false
		self.LastCycleThink = CurTime()
	end

	function ENT:TryLoadResource(typ, amt)
		if amt <= 0 then return 0 end

		local RequiredAmount = self.CycleResources.Inputs[typ]
		if not RequiredAmount or typ == JMod.EZ_RESOURCE_TYPES.POWER then
			return self.BaseClass.TryLoadResource(self, typ, amt)
		end

		local CurrentAmount = self.CycleInputAmounts[typ] or 0
		local AcceptedAmount = math.min(math.max(RequiredAmount - CurrentAmount, 0), amt)
		self.CycleInputAmounts[typ] = CurrentAmount + AcceptedAmount
		return AcceptedAmount
	end

	function ENT:CanStartCycle()
		for ResourceType, RequiredAmount in pairs(self.CycleResources.Inputs) do
			local CurrentAmount
			if ResourceType == JMod.EZ_RESOURCE_TYPES.POWER then
				CurrentAmount = self:GetElectricity()
			else
				CurrentAmount = self.CycleInputAmounts[ResourceType] or 0
			end
			if CurrentAmount < RequiredAmount then return false end
		end
		return true
	end

	function ENT:StartCycle()
		for ResourceType, RequiredAmount in pairs(self.CycleResources.Inputs) do
			if ResourceType ~= JMod.EZ_RESOURCE_TYPES.POWER then
				self.CycleInputAmounts[ResourceType] = (self.CycleInputAmounts[ResourceType] or 0) - RequiredAmount
			end
		end
		self.CycleRunning = true
	end

	function ENT:CompleteCycle()
		local PowerCost = self.CycleResources.Inputs[JMod.EZ_RESOURCE_TYPES.POWER] or 0
		if self:GetElectricity() < PowerCost then return false end
		if PowerCost > 0 then self:ConsumeElectricity(PowerCost) end

		local SpawnPos = self:WorldToLocal(self:GetPos() + self:GetForward() * 75 + self:GetUp() * 30)
		for ResourceType, Amount in pairs(self.CycleResources.Outputs) do
			JMod.MachineSpawnResource(self, ResourceType, Amount, SpawnPos, Angle(0, 0, 0))
		end

		return true
	end

	function ENT:Think()
		local Time = CurTime()
		local Elapsed = Time - self.LastCycleThink
		self.LastCycleThink = Time

		if self:GetState() == JMod.EZ_STATE_ON then
			if not self.CycleRunning and self:CanStartCycle() then
				self:StartCycle()
			end

			if self.CycleRunning then
				self:SetProgress(math.min(self:GetProgress() + Elapsed * 100 / self.CycleTime, 100))
				if self:GetProgress() >= 100 and self:CompleteCycle() then
					self:SetProgress(0)
					self.CycleRunning = false
				end
			end
		end

		self:UpdateWireOutputs()
		self:NextThink(Time + 1)
		return true
	end

	function ENT:Use(activator)
		if not (IsValid(activator) and activator:IsPlayer()) then return end

		local Time = CurTime()
		if self.NextUseTime > Time or self:GetState() < 0 then return end
		self.NextUseTime = Time + 1

		if self:GetState() == JMod.EZ_STATE_ON then
			self:SetState(JMod.EZ_STATE_OFF)
			self:EmitSound("buttons/button18.wav", 60, 80)
		else
			self:SetState(JMod.EZ_STATE_ON)
			self:EmitSound("buttons/button1.wav", 60, 80)
		end
	end
end
