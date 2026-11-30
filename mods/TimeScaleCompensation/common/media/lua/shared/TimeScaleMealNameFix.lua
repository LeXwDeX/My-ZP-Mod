--[[
TimeScaleMealNameFix - Chinese names for Project Cook / vanilla evolved meals.

Project Cook replaces ISAddItemInRecipe.checkName and generates a food name from
the ingredient food types, for example "Rabbit and Vegetable Roast". In MP the
name can be generated on the server with the server language, then stored as a
custom item name; the client translation pack cannot translate that custom name.

This file wraps ISAddItemInRecipe.checkName after Project Cook has generated the
name and translates the known ingredient/recipe words. Unknown names are left
untouched. Only display names change; nutrition, recipes, items and networking
are not touched.
]]--

local ingredients = {
    ["Rabbit"] = "兔肉", ["Rabbits"] = "兔肉",
    ["Fish"] = "鱼肉", ["Fishes"] = "鱼肉",
    ["Vegetable"] = "蔬菜", ["Vegetables"] = "蔬菜",
    ["Potato"] = "土豆", ["Potatoes"] = "土豆",
    ["Tomato"] = "番茄", ["Tomatoes"] = "番茄",
    ["Game"] = "野味",
    ["Lemon"] = "柠檬", ["Lemons"] = "柠檬",
    ["Meat"] = "肉", ["Meats"] = "肉",
    ["Beef"] = "牛肉", ["Pork"] = "猪肉", ["Chicken"] = "鸡肉",
    ["Turkey"] = "火鸡肉", ["Mutton"] = "羊肉", ["Venison"] = "鹿肉",
    ["Duck"] = "鸭肉", ["Goose"] = "鹅肉", ["Bird"] = "鸟肉",
    ["Frog"] = "蛙肉", ["FrogMeat"] = "蛙肉",
    ["Carrot"] = "胡萝卜", ["Carrots"] = "胡萝卜",
    ["Onion"] = "洋葱", ["Onions"] = "洋葱",
    ["Garlic"] = "大蒜", ["Cabbage"] = "卷心菜", ["Cabbages"] = "卷心菜",
    ["Corn"] = "玉米", ["Pea"] = "豌豆", ["Peas"] = "豌豆",
    ["Bean"] = "豆子", ["Beans"] = "豆子", ["Rice"] = "米饭",
    ["Pasta"] = "意面", ["Noodle"] = "面条", ["Noodles"] = "面条",
    ["Mushroom"] = "蘑菇", ["Mushrooms"] = "蘑菇",
    ["Cheese"] = "奶酪", ["Egg"] = "鸡蛋", ["Eggs"] = "鸡蛋",
    ["Apple"] = "苹果", ["Apples"] = "苹果", ["Pear"] = "梨",
    ["Peach"] = "桃子", ["Orange"] = "橙子", ["Banana"] = "香蕉",
    ["Berry"] = "浆果", ["Berries"] = "浆果",
    ["Strawberry"] = "草莓", ["Blueberry"] = "蓝莓", ["Blackberry"] = "黑莓",
    ["Pumpkin"] = "南瓜", ["Pumpkins"] = "南瓜",
    ["Cucumber"] = "黄瓜", ["Cucumbers"] = "黄瓜",
    ["Pepper"] = "辣椒", ["Peppers"] = "辣椒",
    ["Spice"] = "香料", ["Spices"] = "香料",
    ["Herb"] = "香草", ["Herbs"] = "香草",
    ["Salt"] = "盐", ["Sugar"] = "糖", ["Honey"] = "蜂蜜",
    ["Milk"] = "牛奶", ["Butter"] = "黄油", ["Oil"] = "油",
}

local recipeSuffixes = {
    ["Stir Fry"] = "炒",
    ["Roast"] = "烤",
    ["Stew"] = "炖",
    ["Soup"] = "汤",
    ["Pie"] = "派",
    ["Salad"] = "沙拉",
    ["Casserole"] = "砂锅",
    ["Bake"] = "烤",
    ["Curry"] = "咖喱",
    ["Omelette"] = "煎蛋",
    ["Sandwich"] = "三明治",
    ["Taco"] = "塔可",
    ["Burger"] = "汉堡",
    ["Pizza"] = "披萨",
    ["Cake"] = "蛋糕",
    ["Bread"] = "面包",
    ["Bowl"] = "碗",
    ["Plate"] = "盘",
}

local exact = {
    ["Fish and Vegetable Roast"] = "烤鱼肉和蔬菜",
    ["Lemon Rabbit and Vegetable"] = "柠檬兔肉和蔬菜",
    ["Potato and Game Roast"] = "烤土豆和野味",
    ["Rabbit and Potato Roast"] = "烤兔肉和土豆",
    ["Rabbit and Vegetable Roast"] = "烤兔肉和蔬菜",
}

local function translateIngredient(value)
    value = value:gsub("^%s+", ""):gsub("%s+$", "")
    local translated = ingredients[value]
    if translated then
        return translated
    end
    local singular = value:gsub("ies$", "y"):gsub("es$", ""):gsub("s$", "")
    return ingredients[singular]
end

local function translateBody(body)
    local parts = {}
    for part in (body .. " and "):gmatch("(.-) and ") do
        local translated = translateIngredient(part)
        if not translated then
            return nil
        end
        parts[#parts + 1] = translated
    end
    if #parts == 0 then
        return nil
    end
    return table.concat(parts, "和")
end

local function translateMeal(name)
    if type(name) ~= "string" then
        return name
    end
    if exact[name] then
        return exact[name]
    end

    -- Try the longest recipe suffix first ("Stir Fry" before "Fry").
    local suffixOrder = { "Stir Fry", "Roast", "Stew", "Soup", "Pie", "Salad", "Casserole", "Bake", "Curry", "Omelette", "Sandwich", "Taco", "Burger", "Pizza", "Cake", "Bread", "Bowl", "Plate" }
    for _, suffix in ipairs(suffixOrder) do
        local body = name:match("^(.-) " .. suffix .. "$")
        if body then
            local translatedBody = translateBody(body)
            if translatedBody then
                local suffixCN = recipeSuffixes[suffix]
                if suffix == "Roast" or suffix == "Stew" or suffix == "Bake" or suffix == "Curry" then
                    return suffixCN .. translatedBody
                end
                return translatedBody .. suffixCN
            end
        end
    end

    -- Names without a recognised recipe suffix, e.g. "Lemon Rabbit and Vegetable".
    local translatedBody = translateBody(name)
    if translatedBody then
        return translatedBody
    end
    return name
end

local function install()
    if not ISAddItemInRecipe or not ISAddItemInRecipe.checkName or ISAddItemInRecipe._tsMealFix then
        return
    end
    ISAddItemInRecipe._tsMealFix = true
    local original = ISAddItemInRecipe.checkName
    function ISAddItemInRecipe.checkName(baseItem, recipe)
        local result = original(baseItem, recipe)
        if baseItem then
            local ok, name = pcall(function() return baseItem:getName() end)
            if ok and name then
                local translated = translateMeal(name)
                if translated ~= name then
                    pcall(function() baseItem:setName(translated) end)
                end
            end
        end
        return result
    end
end

install()
if not ISAddItemInRecipe or not ISAddItemInRecipe._tsMealFix then
    Events.OnGameStart.Add(install)
end