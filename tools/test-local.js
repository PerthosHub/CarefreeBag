// Lokaal testen zonder Lua (Windows): draait alle tests/scenarios met fengari (Lua in JavaScript).
// Gebruik (vanuit de repo):  node tools/test-local.js
// Eerste keer online installeren in tools/.test-runtime, daarna offline testen.
// Let op: fengari is Lua 5.3, het spel en de CI gebruiken Lua 5.1. Groen hier = bijna altijd groen in de CI;
// de echte controle blijft GitHub Actions (lua5.1 + check_globals.py) na de push.
const fs = require("fs");
const path = require("path");
const { execSync } = require("child_process");

const repo = path.resolve(__dirname, "..");
const home = path.join(__dirname, ".test-runtime");
const mod = path.join(home, "node_modules", "fengari");
if (!fs.existsSync(path.join(mod, "package.json"))) {
	fs.mkdirSync(home, { recursive: true });
	// eigen package.json, anders installeert npm in een bovenliggende map
	const pkg = path.join(home, "package.json");
	if (!fs.existsSync(pkg)) fs.writeFileSync(pkg, JSON.stringify({ name: "cbu-fengari", private: true }));
	console.log("fengari installeren in " + home + " ...");
	try {
		execSync("npm install --ignore-scripts --no-audit --no-fund --fetch-retries=0 --save-exact fengari@0.1.4", { cwd: home, stdio: "inherit" });
	} catch {
		console.error("Installatie mislukt. Open PowerShell in " + repo + " met internettoegang en voer uit: node tools/test-local.js");
		process.exit(1);
	}
}
const { lua, lauxlib, lualib, to_luastring } = require(mod);
process.chdir(repo);
// Broncode van de addon voor io.open in tests/mock.lua (fengari heeft geen io.open)
const sources = {};
for (const f of fs.readdirSync(".")) if (/\.(lua|toc)$/.test(f)) sources[f] = fs.readFileSync(f, "utf8").replace(/\r\n/g, "\n");
const files = fs.readdirSync("tests/scenarios").filter((f) => f.endsWith(".lua")).sort();
let failed = 0;
const runs = [];
for (const f of files) {
	// eerste regel "-- flavors: classic retail" = per WoW-versie draaien (zie tests/run.lua)
	const m = fs.readFileSync("tests/scenarios/" + f, "utf8").split(/\r?\n/)[0].match(/^-- flavors: (.+)$/);
	for (const flavor of (m ? m[1].trim().split(/\s+/) : [""])) runs.push([f, flavor]);
}
for (const [f, flavor] of runs) {
	const L = lauxlib.luaL_newstate();
	lualib.luaL_openlibs(L);
	// Lua 5.1-dingen die fengari mist (unpack, loadstring, math.atan2) en io.open voor de addon-bestanden
	lua.lua_createtable(L, 0, 0);
	for (const name in sources) {
		lua.lua_pushstring(L, to_luastring(sources[name]));
		lua.lua_setfield(L, -2, to_luastring(name));
	}
	lua.lua_setglobal(L, to_luastring("CFB_SOURCES"));
	const pre = `
		unpack = table.unpack
		loadstring = loadstring or load
		local sources = CFB_SOURCES; CFB_SOURCES = nil
		io = io or {}
		io.open = function(p)
			local src = sources[p:match("([^/]+)$")]
			if not src then return nil, p .. ": not found" end
			return { read = function() return src end, close = function() end }
		end
		math.atan2 = math.atan2 or math.atan
		arg = { [1] = "tests/scenarios/${f}", [2] = "${flavor}" }
		local out = {}
		print = function(...) local t = {} for i = 1, select("#", ...) do t[#t+1] = tostring((select(i, ...))) end out[#out+1] = table.concat(t, "\\t") end
		local ok, err = pcall(dofile, "tests/run_one.lua")
		if not ok then out[#out+1] = "stack traceback: " .. tostring(err) end
		return table.concat(out, "\\n")`;
	if (lauxlib.luaL_loadstring(L, to_luastring(pre)) !== 0 || lua.lua_pcall(L, 0, 1, 0) !== 0) {
		console.log("FAIL " + f + " " + flavor + " " + lua.lua_tojsstring(L, -1));
		failed++;
		continue;
	}
	const text = lua.lua_tojsstring(L, -1);
	const bad = text.includes("MISLUKT") || text.includes("stack traceback");
	const n = (text.match(/^ok /gm) || []).length;
	if (bad) { failed++; console.log("FAIL " + f + " " + flavor + "\n" + text); }
	else console.log(`ok   ${(f + (flavor ? " [" + flavor + "]" : "")).padEnd(44)} ${n} checks`);
}
console.log(failed ? failed + " scenario(s) failed" : "all scenarios passed");
process.exit(failed ? 1 : 0);
