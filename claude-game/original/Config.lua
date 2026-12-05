-- Roadster Escape: shared constants and server-priced garage catalog.
local Config = {}
Config.Version = 1
Config.Title = "ROADSTER ESCAPE"
Config.RoadWidth = 44
Config.Lanes = {-15, -5, 5, 15}
Config.MaxX = 18
Config.BaseSpeed = 100
Config.MaxSpeed = 145
Config.BaseFlightDuration = 2.8
Config.FlightHeight = 15
Config.RollDuration = 0.75
Config.RechargeTime = 7
Config.MaxHP = 3
Config.CashPerSecond = 8
Config.NearMissCash = 15
Config.RollCash = 10
Config.SnapshotInterval = 0.08
Config.UpgradePrices = {
    Boost = {200, 500, 1000, 1800, 3000},
    Speed = {200, 500, 1000, 1800, 3000},
    Handling = {150, 400, 850, 1500, 2500},
}
Config.UpgradeDescriptions = {
    Boost = "Longer rocket flight and quicker recharge",
    Speed = "Higher cruising speed",
    Handling = "Faster, smoother steering response",
}
Config.Cosmetics = {
    Paint = {
        {id="Silver", name="Liquid Silver", color={185,191,202}, cost=0},
        {id="Red", name="Signature Red", color={198,35,45}, cost=250},
        {id="Black", name="Obsidian", color={27,31,40}, cost=300},
        {id="White", name="Pearl White", color={235,239,244}, cost=300},
        {id="Blue", name="Electric Blue", color={35,107,237}, cost=500},
        {id="Gold", name="Champagne Gold", color={205,168,95}, cost=1000},
    },
    BoostColor = {
        {id="Ice", name="Ice Blue", color={112,223,255}, cost=0},
        {id="Orange", name="Afterburner", color={255,144,49}, cost=250},
        {id="Green", name="Ion Green", color={136,255,105}, cost=400},
        {id="Violet", name="Ultraviolet", color={166,119,255}, cost=500},
        {id="White", name="White Hot", color={245,250,255}, cost=750},
    },
    Interior = {
        {id="Ivory", name="Ivory", color={225,220,206}, cost=0},
        {id="Black", name="Carbon Black", color={34,38,45}, cost=200},
        {id="Tan", name="Saddle Tan", color={155,103,62}, cost=350},
        {id="Red", name="Sport Red", color={145,34,43}, cost=500},
    },
}
Config.Catalog = Config.Cosmetics
Config.TrafficColors = {
    {211,220,228}, {47,64,91}, {191,66,48}, {217,170,63},
    {65,105,101}, {98,92,120}, {45,49,57}, {164,171,181},
}
function Config.findCosmetic(category, id)
    local catalog = Config.Cosmetics[category]
    if catalog then
        for _, item in ipairs(catalog) do
            if item.id == id then return item end
        end
    end
    return nil
end
function Config.newProfile()
    return {
        cash=0, best=0, tutorialDone=false,
        levels={Boost=0, Speed=0, Handling=0},
        equipped={Paint="Silver", BoostColor="Ice", Interior="Ivory"},
        owned={Paint={Silver=true}, BoostColor={Ice=true}, Interior={Ivory=true}},
    }
end
return Config
