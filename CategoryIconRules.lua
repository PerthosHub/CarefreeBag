-- Specifieke omschrijvingen voor algemene woorden. Vergelijk hele woorden, ook bij leestekens.
local _, ns = ...
local rules = {
	{"INV_Potion_76", "mana pot|mana pots|mana potion|mana potions|mana|manapot|manapots|manatrank"},
	{"INV_Potion_54", "pot|pots|potion|potions|potjes|drankjes|trank|tränke|pociones|pozioni|poções|зелья"},
	{"INV_Alchemy_Elixir_05", "buff|buffs|flask|flasks|elixir|elixirs|flacons|fläschchen|frascos|фласки"},
	{"INV_Misc_Food_14", "food|eten|cooking|koken|meat|vlees|essen|kochen|nourriture|cuisine|comida|cocina|cibo|cucina|еда"},
	{"INV_Drink_07", "drink|drinks|drinken|water|trinken|boissons|bebidas|напитки"},
	{"Trade_Engraving", "enchant|enchants|enchanting|disenchant|de|verzaubern|enchantement|encantamiento|incantamento|encantamento|чары"},
	{"Trade_Mining", "mining|mine|ore|ores|erts|bars|ingots|bergbau|erz|minage|minería|mineração|руда"},
	{"Trade_Herbalism", "herb|herbs|herbalism|kruiden|kräuter|kräuterkunde|herbes|plantes|hierbas|ervas|erbe|травы"},
	{"Trade_Alchemy", "alch|alchy|alchemy|alchemie|alchimie|alquimia|alchimia|алхимия"},
	{"Trade_Tailoring", "tailor|tailoring|cloth|linen|stof|stoffen|schneiderei|stoff|couture|tissu|sastrería|alfaiataria|ткань"},
	{"Trade_LeatherWorking", "leatherworking|lw|leather|skinning|leer|hides|leder|lederverarbeitung|cuir|cuero|couro|кожа"},
	{"Trade_Engineering", "engineering|engi|eng|engineer|ingenieurskunst|ingénierie|ingeniería|engenharia|инженерия"},
	{"Trade_BlackSmithing", "blacksmith|blacksmithing|smithing|bs|smeden|schmiedekunst|forge|herrería|ferraria|кузнечное"},
	{"Trade_Fishing", "fishing|fish|vissen|vis|angeln|fisch|pêche|poisson|pesca|рыба"},
	{"Spell_Holy_SealOfSacrifice", "first aid|ehbo|bandage|bandages|verband|erste hilfe|secourisme|бинты"},
	{"INV_Misc_Gem_Diamond_01", "gems|gem|jewelcrafting|jc|edelstenen|edelsteine|gemmes|gemas|камни"},
	{"INV_Scroll_03", "scrolls|scroll|inscription|glyphs|rollen|parchemins|свитки"},
	{"INV_Misc_Hammer_01", "craft|crafts|crafting|craftables|mats|mat|materials|material|profession|professions|tradeskill|beroepen|materialen|grondstoffen|berufe|materialien|métiers|matériaux|materiales|materiais|materiali|материалы"},
	{"INV_Shield_06", "tank|tanking|tanks|shield|shields|prot|schild|танк"},
	{"Spell_Holy_FlashHeal", "healing|healer|heals|heal|resto|heiler|soins|cura|хил"},
	{"Ability_DualWield", "dps|damage|melee|schade|schaden|урон"},
	{"INV_Sword_04", "weapon|weapons|wep|weps|swords|wapens|waffen|armes|armas|armi|оружие"},
	{"INV_Helmet_03", "gear|equipment|armor|armour|set|sets|outfit|uitrusting|rüstung|ausrüstung|équipement|equipo|equipamento|экипировка"},
	{"INV_Jewelry_Ring_03", "ring|rings|ringen|trinket|trinkets|jewelry|bijoux|кольца"},
	{"INV_BannerPVP_01", "pvp|honor|honour|arena|battleground|bg|eer|ehre|honneur|честь"},
	{"INV_Misc_Head_Dragon_01", "raid|raids|raiding|рейд"},
	{"INV_Misc_StoneTablet_01", "dungeon|dungeons|instance|instances|heroic|kerker|donjon|mazmorra|подземелья"},
	{"INV_Misc_Coin_01", "sell|vendor|junk|trash|grey|gray|verkopen|rommel|verkaufen|müll|vendre|vender|vendere|хлам"},
	{"INV_Letter_15", "mail|send|post|alt|alts|verzenden|courrier|correo|posta|почта"},
	{"INV_Misc_Book_09", "quest|quests|questing|questen|missies|aufgaben|quêtes|misiones|missões|задания"},
	{"INV_Misc_Key_03", "key|keys|keyring|sleutel|sleutels|schlüssel|clés|llaves|chiavi|chaves|ключи"},
	{"Ability_Mount_RidingHorse", "mount|mounts|reiten|reittiere|montures|monturas|маунты"},
	{"Ability_Hunter_BeastCall", "pets|pet|companions|huisdieren|haustiere|mascottes|mascotas|питомцы"},
	{"INV_Misc_Rune_01", "hearthstone|hs|travel|teleport|portals|reizen|reisen|voyage|viaje|путешествия"},
	{"INV_Banner_03", "rep|reputation|faction|reputatie|ruf|réputation|reputación|репутация"},
	{"INV_Ammo_Arrow_01", "ammo|arrows|bullets|pijlen|munitie|munition|flèches|боеприпасы"},
	{"INV_Misc_Bag_08", "misc|other|overig|sonstiges|autres|otros|outros|altro|прочее"},
}
local path = "Interface\\Icons\\"
table.insert(rules, 1, {"Interface\\Minimap\\Tracking\\Auctioneer", "ah|auction|auctions|auctionhouse|veiling|veilinghuis|auktionshaus|enchères|subastas|leilão|аукцион"})
table.insert(rules, 2, {"Interface\\Minimap\\Tracking\\Banker", "bank|storage|opslag|banque|banco|banca|банк"})

ns.IconSuggestions = {}
for i, rule in ipairs(rules) do
	if not rule[1]:find("\\", 1, true) then rule[1] = path .. rule[1] end
	ns.IconSuggestions[i] = rule[1]
end

local function Normalize(s)
	return " " .. (strlower or string.lower)(s):gsub("[%s%p]+", " ") .. " "
end

function ns.SuggestIcon(name)
	local text = Normalize(name or "")
	for _, rule in ipairs(rules) do
		for word in rule[2]:gmatch("[^|]+") do
			if text:find(" " .. word .. " ", 1, true) then return rule[1] end
		end
	end
end
