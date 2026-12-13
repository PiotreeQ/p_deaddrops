--- Helpers both sides use: money as text and reputation levels.

--- 2400 -> "$2,400"
function FormatMoney(amount)
    local text = tostring(math.floor(tonumber(amount) or 0))
    local sign = ''
    if text:sub(1, 1) == '-' then
        sign, text = '-', text:sub(2)
    end
    text = text:reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
    return sign .. Config.Currency .. text
end

--- Level (1..n) for an amount of reputation points, and the points the next level needs (nil at the top)
function LevelOf(points)
    local levels = Config.Reputation.levels
    local level = 1
    for i = 1, #levels do
        if points >= levels[i].points then level = i end
    end
    return level, levels[level + 1] and levels[level + 1].points or nil
end
