import { execFileSync } from "node:child_process";
import test from "node:test";

test("the runtime consumable catalogue matches the pinned primary-source facts", () => {
	execFileSync(process.execPath, ["scripts/build-consumables.mjs", "--check"], {
		cwd: new URL("../", import.meta.url),
		stdio: "pipe",
	});

});

test("the bandage catalogue matches the pinned Forever item facts", () => {
	execFileSync(process.execPath, ["scripts/build-bandages.mjs", "--check"], {
		cwd: new URL("../", import.meta.url),
		stdio: "pipe",
	});
});
