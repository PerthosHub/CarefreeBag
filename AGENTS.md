# CarefreeBag

Voer na elke codewijziging vóór afronding vanuit de projectmap `node tools/test-local.js` uit. Meld de uitslag en eventuele beperkingen. Onderzoek fouten en herhaal de tests na herstel.

Fengari is op Johans Windows-pc al geïnstalleerd in `tools/.test-runtime/`. De tests werken offline. Bij een nieuwe checkout installeert het script Fengari automatisch en is eenmalig internet nodig. Houd de runtime buiten Git en de addon-release.

De scenario's gebruiken een nagebootste WoW-API. Controleer visuele wijzigingen ook in het spel of vermeld dat die controle nog openstaat. GitHub Actions controleert daarnaast Lua 5.1, vertalingen en globale variabelen.
