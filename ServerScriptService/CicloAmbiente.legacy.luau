--!strict

-- Script de servidor ativo (RunContext Legacy): define a origem do relógio do ciclo
-- dia/noite; todos os clientes calculam a mesma hora (ControladorCicloAmbiente).
-- Não remover: sem este atributo o cliente nunca aplica a iluminação do ciclo.
workspace:SetAttribute("InicioCicloAmbiente", workspace:GetServerTimeNow())
