local Catalog = {}
Catalog.Items = {
    Ore = {name = "Alloy ore", cap = 99},
    Circuit = {name = "Circuit", cap = 99},
    PulseCharge = {name = "Pulse Charge", cap = 20},
}
Catalog.Recipes = {
    PulseCharge = {name = "Pulse Charge", output = "PulseCharge", count = 1, ingredients = {Ore = 3, Circuit = 1}},
}
Catalog.Shop = {
    MeridianTrail = {name = "Meridian trail", milestone = true, color = {136, 247, 222}},
    CyanTrail = {name = "Cyan trail", price = 25, color = {83, 224, 225}},
    GoldTrail = {name = "Gold trail", price = 45, color = {255, 196, 101}},
}
Catalog.QuestGoal = 5
Catalog.QuestReward = 60
Catalog.PuzzleSequence = {2, 1, 3}
Catalog.DashCost = 25
Catalog.DashCooldown = 1.5
return Catalog
