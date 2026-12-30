-- A sitter in the portrait studio: it stands where it was put.
local self = require('openmw.self')
return { engineHandlers = { onActive = function() self:enableAI(false) end } }
