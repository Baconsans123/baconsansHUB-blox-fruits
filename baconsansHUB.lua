-- Переделанное меню с нуля (базовый каркас)
-- Вдохновлено классическими хаб-меню, но собрано чисто и модульно

local CustomMenu = {
    Title = "NEXUS // REWORKED HUB",
    Version = "v1.0-custom",
    IsOpen = true,
    ActiveTab = "Main",
    Settings = {
        AutoFarm = false,
        SpeedBoost = 16,
        EspEnabled = false,
    }
}

-- Вкладки меню (взяты за основу из стандартных хабов и переименованы/перегруппированы)
CustomMenu.Tabs = {
    Main = {
        { type = "toggle", label = "Авто-действие (Reworked)", key = "AutoFarm" },
        { type = "slider", label = "Скорость передвижения", key = "SpeedBoost", min = 16, max = 100 },
    },
    Visuals = {
        { type = "toggle", label = "Подсветка целей (ESP)", key = "EspEnabled" },
    },
    Misc = {
        { type = "button", label = "Сбросить настройки", action = function()
            CustomMenu.Settings.AutoFarm = false
            CustomMenu.Settings.SpeedBoost = 16
            CustomMenu.Settings.EspEnabled = false
            print("[Menu] Настройки сброшены к стандартным.")
        end }
    }
}

function CustomMenu:ToggleMenu()
    self.IsOpen = not self.IsOpen
    print(string.format("[%s] Состояние меню: %s", self.Title, self.IsOpen and "ОТКРЫТО" or "СКРЫТО"))
end

function CustomMenu:SetValue(key, value)
    if self.Settings[key] ~= nil then
        self.Settings[key] = value
        print(string.format("[Config] %s = %s", key, tostring(value)))
    end
end

function CustomMenu:RenderPreview()
    if not self.IsOpen then return end
    print("=== " .. self.Title .. " (" .. self.Version .. ") ===")
    for tabName, items in pairs(self.Tabs) do
        local marker = (self.ActiveTab == tabName) and "[*]" or "[ ]"
        print(marker .. " Вкладка: " .. tabName .. " (элементов: " .. #items .. ")")
    end
end

-- Пример запуска
CustomMenu:RenderPreview()
CustomMenu:SetValue("AutoFarm", true)
