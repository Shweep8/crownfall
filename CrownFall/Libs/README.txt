Libraries embedded in CrownFall, unmodified:

- LibStub (minor 2), from the Ace3 repository (github.com/WoWUIDev/Ace3). Public domain.
- CallbackHandler-1.0 (minor 8), from the Ace3 repository. Ace3 license (LICENSE.txt in its folder).
- LibDataBroker-1.1 (minor 4), from github.com/tekkub/libdatabroker-1-1.
- LibDBIcon-1.0 (minor 56), as embedded in BagSmith. Official project: curseforge.com/wow/addons/libdbicon-1-0.
- LibDeflate 1.0.2-release, from github.com/SafeteeWoW/LibDeflate. zlib license (LICENSE.txt in its folder).
  It compresses the CrownFall string (Export) and the entries officers' copies send each other.
- AceComm-3.0 (minor 14) with ChatThrottleLib, from the Ace3 repository. Ace3 license (LICENSE.txt in its folder).
  They split long addon messages into pieces and pace them, so CrownFall never floods the guild or group channels.

If another addon loads newer copies, LibStub uses those.
