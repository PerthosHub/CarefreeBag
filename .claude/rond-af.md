# Rond af: extra punten voor CarefreeBag
De gedeelde skill `rond-af` (werkplek) volgt deze punten erbij.

## Review
- per karakter via `CharEntry()`; test met **twee karakters met dezelfde voornaam**;
- elke nieuwe tekst in **alle 8 talen** (`Locales.lua`);
- WoW-API die per versie verschilt (retail / Forever / Classic);
- nieuwe instelling of omzetting van oude gegevens: in `SAVED()` en gecontroleerd in `KeptAll()` (test `24_update_keeps_settings.lua`).

## Docs
- `CHANGELOG.md`: alleen als spelers iets merken, onder een kop voor de volgende versie (Engels, in spelerstaal, stijl: zie "Uitbrengen" in `CLAUDE.md`).

## Checks
- Ook `python3 tests/check_locales.py` (als Python er is; anders draait de CI hem).
- Testrun: `gh run list --workflow test.yml --limit 1`.

## Publiceren bij afronden
- Bij een opdracht om CarefreeBag af te ronden hoort ook publicatie op CurseForge en Wago, tenzij Johan anders vraagt. Alleen committen of pushen is geen releaseopdracht.
- Bij spelerswijzigingen vóór de tests versie en changelog bijwerken. Na groene tests op main de geteste commit taggen volgens CLAUDE.md. Publiceer geen ongetest lokaal werk en maak geen nieuwe release voor alleen documentatie.
- Controleer de releaseworkflow en beide uploads. Meld per platform wat bevestigd is. Controleer bij een bestaande tag of gedeeltelijke release eerst de status om dubbel uploaden te voorkomen.
