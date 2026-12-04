AddCSLuaFile()
ENT.Type = "anim"
ENT.PrintName = "EZ Sump Pump"
ENT.Author = "JMod"
ENT.Category = "JMod - EZ Machines"
ENT.Spawnable = true
ENT.AdminSpawnable = false
ENT.Base = "ent_jack_gmod_ezmachine_base"
ENT.Model = "models/props_c17/TrapPropeller_Engine.mdl"
ENT.Mass = 100
ENT.EZupgradable = true
ENT.EZconsumes = {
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
	Inputs = {
		[JMod.EZ_RESOURCE_TYPES.POWER] = 15
	},
	Outputs = {
		[JMod.EZ_RESOURCE_TYPES.WATER] = 100
	}
}

function ENT:CustomSetupDataTables()
	self:NetworkVar("Float", 1, "Progress")
end

if SERVER then
	function ENT:CustomInit()
		self.NextUseTime = 0
		self:SetProgress(0)
		self.CycleRunning = false
		self.LastProgressUpdate = CurTime()

		local Prop = ents.Create("prop_physics")

		if IsValid(Prop) then
			Prop:SetModel("models/props_lab/tpplug.mdl")
			Prop:SetPos(self:GetPos() + self:GetUp() * 20)
			Prop:SetAngles(self:GetAngles())
			Prop:Spawn()
			Prop:Activate()

			constraint.Rope(Prop, self, 0, 0, Vector(0, 0, 0), Vector(0, 0, 0), 350, 0, 0, 2, "cable/cable2", false)

			self.PumpPlug = Prop
		end
	end

	function ENT:StartPumpSound()
		if self.SoundLoop then return end
		self.SoundLoop = CreateSound(self, "snds_jack_gmod/big_electric_motor_start_loop.wav")
		self.SoundLoop:SetSoundLevel(65)
		self.SoundLoop:Play()
	end

	function ENT:StopPumpSound()
		if not self.SoundLoop then return end
		self.SoundLoop:Stop()
		self.SoundLoop = nil
	end

	function ENT:Use(activator)
		if not (IsValid(activator) and activator:IsPlayer()) then return end

		local Time = CurTime()
		if self.NextUseTime > Time or self:GetState() < 0 then return end
		self.NextUseTime = Time + 1

		if self:GetState() == JMod.EZ_STATE_ON then
			self:SetState(JMod.EZ_STATE_OFF)
			self:StopPumpSound()
			self:EmitSound("buttons/button18.wav", 60, 80)
		else
			self:SetState(JMod.EZ_STATE_ON)
			self:EmitSound("buttons/button1.wav", 60, 80)
		end
	end

	function ENT:OnRemove()
		self:StopPumpSound()
		if IsValid(self.PumpPlug) then
			self.PumpPlug:Remove()
		end
	end

	function ENT:Think()
		local Time = CurTime()
		local Elapsed = Time - self.LastProgressUpdate
		self.LastProgressUpdate = Time
		local HasWater = IsValid(self.PumpPlug) and self.PumpPlug:WaterLevel() > 0
		local IsOn = self:GetState() == JMod.EZ_STATE_ON

		if IsOn and HasWater then
			local PowerCost = self.CycleResources.Inputs[JMod.EZ_RESOURCE_TYPES.POWER] or 0
			if not self.CycleRunning and self:GetElectricity() >= PowerCost then
				self.CycleRunning = true
			end

			if self.CycleRunning then
				self:SetProgress(math.min(self:GetProgress() + Elapsed * 100 / self.CycleTime, 100))
				if self:GetProgress() >= 100 and self:GetElectricity() >= PowerCost then
					if PowerCost > 0 then self:ConsumeElectricity(PowerCost) end

					local SpawnPos = self:WorldToLocal(self:GetPos() + self:GetForward() * 75 + self:GetUp() * 30)
					for ResourceType, Amount in pairs(self.CycleResources.Outputs) do
						JMod.MachineSpawnResource(self, ResourceType, Amount, SpawnPos, Angle(0, 0, 0))
					end

					self:SetProgress(0)
					self.CycleRunning = false
				end
			end
		end

		if IsOn and HasWater and self.CycleRunning and self:GetElectricity() > 0 then
			self:StartPumpSound()
		else
			self:StopPumpSound()
		end

		self:UpdateWireOutputs()
		self:NextThink(Time + 0.5)
		return true
	end
end

if CLIENT then
	function ENT:Draw()
		self:DrawModel()

		JMod.HoloGraphicDisplay(self, Vector(0, 12, 10), Angle(-90, 0, 90), 0.04, 300, function()
			local Opacity = math.random(50, 150)
			local Progress = math.Clamp(self:GetProgress() / 100, 0, 1)
			local MaxPower = math.max(self.MaxElectricity or 0, 1)
			local Electricity = self:GetElectricity()
			local Power = math.Clamp(Electricity / MaxPower, 0, 1)

			draw.SimpleTextOutlined("PROGRESS", "JMod-Display", 0, 0, Color(255, 255, 255, Opacity), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 3, Color(0, 0, 0, Opacity))
			draw.SimpleTextOutlined(math.Round(Progress * 100) .. "%", "JMod-Display", 0, 30, JMod.GoodBadColor(Progress, true, Opacity), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 3, Color(0, 0, 0, Opacity))
			draw.SimpleTextOutlined("POWER", "JMod-Display", 0, 75, Color(255, 255, 255, Opacity), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 3, Color(0, 0, 0, Opacity))
			draw.SimpleTextOutlined(math.Round(Electricity) .. "/" .. math.Round(MaxPower), "JMod-Display", 0, 105, JMod.GoodBadColor(Power, true, Opacity), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 3, Color(0, 0, 0, Opacity))
		end)
	end
end

-- this was a pain to do