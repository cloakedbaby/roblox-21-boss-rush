--!strict

export type TreadmillTier = {
	PowerPerTick: number,
	CoinsPerTick: number,
	RequiredPower: number,
}

local TreadmillConfig = {
	TagName = "Treadmill",
	TickInterval = 1.0, -- 1초마다 보상 지급
	Tiers = {
		[1] = { PowerPerTick = 5, CoinsPerTick = 2, RequiredPower = 0 },
		[2] = { PowerPerTick = 15, CoinsPerTick = 6, RequiredPower = 100 },
		[3] = { PowerPerTick = 30, CoinsPerTick = 12, RequiredPower = 500 },
	} :: { [number]: TreadmillTier },
}

return TreadmillConfig
