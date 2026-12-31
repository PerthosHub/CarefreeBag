// Read only the flat numeric release snapshot. Never run SavedVariables as Lua.
const fs = require("node:fs");
const path = require("node:path");
const root = path.resolve(__dirname, "..");
const saved = process.argv[2];
if (!saved) throw Error("Usage: node tools/design-defaults.js <CarefreeBag.lua> [--apply]");
const data = fs.readFileSync(saved, "utf8");
const block = /^(?:\t| {1,4})?\["devRelease"\]\s*=\s*\{([^{}]*)\}/m.exec(data);
if (!block) {
	console.log("No approved design snapshot. Keeping current defaults.");
	process.exit(0);
}
const values = new Map([...block[1].matchAll(/\["(\w+)"\]\s*=\s*(\d+)\s*,/g)].map(m=>[m[1],Number(m[2])]));
const options = fs.readFileSync(path.join(root,"Options.lua"),"utf8");
const file = path.join(root, "BagWindow.lua");
const source = fs.readFileSync(file, "utf8");
const result = source.replace(/ns\.designDefaults = \{[^}]+\}/, section =>
	section.replace(/(\w+) = (\d+)/g, (original, key, old) => {
		const range = options.match(new RegExp('\\{"'+key+'","[^"]+",(\\d+),(\\d+),'));
		const value = values.get(key);
		if (!range || value == null || value < +range[1] || value > +range[2]) throw Error("Invalid or missing setting: "+key);
		values.delete(key);
		if (value !== +old) console.log(key, old, "->", value);
		return key+" = "+value;
	}));
if (values.size) throw Error("Unexpected settings in snapshot");
if (process.argv[3] === "--apply" && result !== source) fs.writeFileSync(file,result);
