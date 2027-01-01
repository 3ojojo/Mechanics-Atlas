-- Build a deterministic planting plan with room around terminals, paths and fixed trees.
local GardenPlan = {}
function GardenPlan.clear(x,z,radius,layout,placed)
    -- Streams, the central path and the border trees keep their own space.
    if math.abs(x)-radius<10 or math.abs(x)+radius>36 or z-radius < -31 then return false end
    for _,kiosk in ipairs(layout.terminals) do
        if math.abs(x-kiosk.x)<layout.courtyardHalfWidth+radius+.6
            and math.abs(z-kiosk.z)<layout.courtyardHalfDepth+radius+.6 then return false end
    end
    for _,tree in ipairs(layout.trees) do
        if (x-tree.x)^2+(z-tree.z)^2 < (radius+tree.radius+.6)^2 then return false end
    end
    for _,plant in ipairs(placed or {}) do
        if (x-plant.x)^2+(z-plant.z)^2 < (radius+plant.radius+.35)^2 then return false end
    end
    return true
end
function GardenPlan.generate(random,layout)
    local placed = {}
    for row=0,4 do
        for _,side in ipairs({-1,1}) do
            for column=0,2 do
                local x=side*(15+column*8+random:integer(-16,16)/10)
                local z=-24+row*9+random:integer(-16,16)/10
                local h=random:integer(4,11)
                local flowers=(row+column)%3==0
                local radius=flowers and 2.8 or h*.46
                if not GardenPlan.clear(x,z,radius,layout,placed) then
                    flowers,radius=true,2.8
                end
                if GardenPlan.clear(x,z,radius,layout,placed) then
                    table.insert(placed,{x=x,z=z,height=h,flowers=flowers,radius=radius,tint=random:integer(1,5)})
                end
            end
        end
    end
    return placed
end
return GardenPlan
