-- Whether a new game that starts at a later mission (scripts/datum/start.lua)
-- carries the campaign on from there, as if the earlier missions were done:
-- the playtest package's launcher (tools/package.sh --playtest) replaces this
-- file and start.lua. The game starts at mission 1, so it never matters there.
return false
