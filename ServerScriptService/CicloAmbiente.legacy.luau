--!strict

-- O servidor define somente a origem do relogio; todos os clientes calculam a mesma hora.
workspace:SetAttribute("InicioCicloAmbiente", workspace:GetServerTimeNow())
