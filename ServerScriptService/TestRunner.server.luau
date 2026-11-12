--!strict

local RunService = game:GetService("RunService")

if not RunService:IsStudio() and not game:GetAttribute("RunAutomatedTests") then
    return
end

local testsFolder = script.Parent:WaitForChild("Tests")
local passed = 0
local failed = 0

for _, module in testsFolder:GetChildren() do
    if module:IsA("ModuleScript") and module.Name:match("Test$") then
        local success, result = pcall(function()
            local run = require(module)
            run()
        end)
        if success then
            passed += 1
            print(`[RUM Test] PASS {module.Name}`)
        else
            failed += 1
            warn(`[RUM Test] FAIL {module.Name}: {result}`)
        end
    end
end

game:SetAttribute("RUM_TestPassed", passed)
game:SetAttribute("RUM_TestFailed", failed)
print(`[RUM Test] {passed} passaram; {failed} falharam`)
