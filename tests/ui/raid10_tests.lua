-- A raid of 10 with a Waitlist, start to Award (Shweep, 9 Dec: "raids are 10, 20 and 40 - we need to handle each of those
-- + any waitlists"). The checks are in raid_night.lua. Mock results: CrownFall against the mock client, not the real game.
require("raid_night").Night(10)
