// Downloads the people and their movements, and prepares them for the game.
//
//   npm install
//   npm run build
//
// Everything comes from Microsoft Rocketbox (MIT license, see assets/people/LICENSE.txt):
// https://github.com/microsoft/Microsoft-Rocketbox
//
// The files there are FBX with large TGA pictures. This turns each person into one
// small .glb file. All men share one skeleton size and all women another, so there
// are two files with movements: moves_m.glb and moves_f.glb.
//
// To add a person, add their folder name to PEOPLE and to scripts/people/looks.gd.
// To add a movement, add a line to MOVES.

import { execFile } from 'node:child_process';
import { chmod, mkdir, mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import { Logger, NodeIO } from '@gltf-transform/core';
import { dedup, prune, unpartition } from '@gltf-transform/functions';
import sharp from 'sharp';

// A fixed version, so the files can never change without us noticing.
const SOURCE = 'https://raw.githubusercontent.com/microsoft/Microsoft-Rocketbox/0943055db6ec570bcef9f2c8b41c9e5467c808f9/';
const OUTPUT = fileURLToPath(new URL('../../assets/people/', import.meta.url));

const PLAYER = 'Adults/Male_Adult_17';
const PEOPLE = [
	'Adults/Female_Adult_01', 'Adults/Female_Adult_03', 'Adults/Female_Adult_05', 'Adults/Female_Adult_06',
	'Adults/Female_Adult_07', 'Adults/Female_Adult_08', 'Adults/Female_Adult_09', 'Adults/Female_Adult_12',
	'Adults/Female_Adult_14', 'Adults/Female_Adult_17', 'Professions/Business_Female_01', 'Professions/Business_Female_02',
	'Adults/Male_Adult_01', 'Adults/Male_Adult_03', 'Adults/Male_Adult_04', 'Adults/Male_Adult_05',
	'Adults/Male_Adult_06', 'Adults/Male_Adult_08', 'Adults/Male_Adult_09', 'Adults/Male_Adult_10',
	'Adults/Male_Adult_12', 'Adults/Male_Adult_13', 'Adults/Male_Adult_14', 'Adults/Male_Adult_18',
	'Adults/Male_Adult_20', 'Professions/Business_Male_05', 'Professions/Delivery_Male_01',
	'Professions/Gardener_Male_01', 'Professions/Medical_Male_01',
	// The ones with a special part to play, see scripts/life.
	'Adults/Female_Party_01', 'Adults/Female_Party_02', 'Professions/Business_Male_01', 'Professions/Business_Male_02',
	'Professions/Business_Male_03', 'Professions/Sports_Female_02',
	'Professions/Sports_Male_02', 'Professions/Sports_Male_03', 'Professions/Sports_Male_04', 'Professions/Pilot_Male_01', 'Professions/Chef_Female_01',
];

// name in the game: the file's name, without "m_" or "f_". Walks move forward in
// their file; we measure how fast and then take that out, because the game moves people.
const MOVES = {
	idle: 'idle_neutral_01', look_around: 'idle_look_around_01', wait: 'idle_waiting_01',
	phone: 'cell_phone_talk_01', photo: 'take_picture',
	walk: 'walk_neutral_01', walk_relaxed: 'walk_stroll_01', walk_cool: 'walk_cool_01',
	walk_busy: 'walk_fast_01', walk_slow: 'walk_slow_01', run: 'run_neutral_01', sprint: 'run_fast_01',
	talk: 'gestic_talk_neutral_02', talk_relaxed: 'gestic_talk_relaxed_01', talk_excited: 'gestic_talk_excited_01',
	listen: 'gestic_listen_neutral_01', nod: 'gestic_listen_accept_01', laugh: 'gestic_laugh_low',
	greet: 'wave_01', annoyed: 'gestic_talk_angry_02', shrug: 'gestic_shrug_01',
	cheer: 'cheer_01', clap: 'claphands_01', dance: 'dancing_cool', dance_wild: 'dancing_aggressive',
	sit: 'sit_chair_idle_neutral_01', sit_look: 'sit_chair_idle_look_around', sit_talk: 'sit_chair_gestic_shrug_01',
	text: 'cell_phone_textmessage', music: 'headphones_idle', drink: 'drink_drinking', drink_idle: 'drink_idle',
	read: 'newspaper_hand_idle', nervous: 'gestic_talk_nervous_01', present: 'gestic_presentation_right_01',
	silly: 'dancing_silly', stretch: 'idle_stretch_arms_01', jog: 'run_slow_01', crouch: 'crouch_idle', think: 'gestic_thoughtful_01',
	sit_table: 'sit_table_idle_neutral_01', sit_think: 'sit_chair_gestic_thoughtful', laugh_loud: 'gestic_laugh_loud',
};
const ANIMALS = { Dog_Beagle_01: 'beagle', Dog_GermanShepard_01: 'shepherd_dog', Bird_Sparrow_01: 'sparrow' };

const LONGEST = 12.0; // Seconds. Some files wait around for a whole minute.
// The game moves the face itself (scripts/people/face.gd), so movements leave it alone.
const FACE = /Eye|Jaw|Lip|Tongue|Mouth|Masseter|Caninus|Cheek|Eyebrow|MNose|Nub$|Footsteps|Helper/;

const run = promisify(execFile);
const io = new NodeIO().setLogger(new Logger(Logger.Verbosity.WARN));
const system = { win32: 'Windows_NT', darwin: 'Darwin', linux: 'Linux' }[process.platform];
const converter = path.join(path.dirname(createRequire(import.meta.url).resolve('fbx2gltf/package.json')),
	'bin', system, process.platform === 'win32' ? 'FBX2glTF.exe' : 'FBX2glTF');
// "npm run build -- moves", "-- people" or "-- animals" makes only that part again.
const only = process.argv[2];
const temporary = await mkdtemp(path.join(os.tmpdir(), 'ogr-people-'));

async function download(file, optional = false) {
	for (let attempt = 1; ; attempt++) {
		const response = await fetch(SOURCE + file).catch((error) => ({ status: error.message }));
		if (response.ok) return Buffer.from(await response.arrayBuffer());
		if (optional && response.status === 404) return null;
		if (attempt === 4) throw new Error(`${file}: ${response.status}`);
		await new Promise((done) => setTimeout(done, attempt * 1500));
	}
}

async function readFbx(file, name) {
	const from = path.join(temporary, `${name}.fbx`);
	const to = path.join(temporary, `${name}.glb`);
	await writeFile(from, await download(file));
	await run(converter, ['-b', '-i', from, '-o', to, '--anim-framerate', 'bake30']);
	return io.read(to);
}

// TGA is a very old and simple format: a short header, then blue, green, red (and
// alpha) for every dot. "RLE" files store repeated dots only once.
function readTga(bytes) {
	const type = bytes[2], width = bytes.readUInt16LE(12), height = bytes.readUInt16LE(14);
	const size = bytes[16] / 8, fromTop = (bytes[17] & 0x20) !== 0;
	if ((type !== 2 && type !== 10) || size < 3) throw new Error(`unknown kind of TGA: ${type}, ${size}`);
	const raw = Buffer.alloc(width * height * size);
	let at = 18 + bytes[0];
	if (type === 2) bytes.copy(raw, 0, at, at + raw.length);
	else for (let out = 0; out < raw.length;) {
		const count = (bytes[at] & 0x7f) + 1, repeated = (bytes[at++] & 0x80) !== 0;
		for (let i = 0; i < count; i++, out += size) {
			bytes.copy(raw, out, at, at + size);
			if (!repeated) at += size;
		}
		if (repeated) at += size;
	}
	const data = Buffer.alloc(raw.length);
	for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) {
		const from = ((fromTop ? y : height - 1 - y) * width + x) * size, to = (y * width + x) * size;
		data[to] = raw[from + 2]; data[to + 1] = raw[from + 1]; data[to + 2] = raw[from];
		if (size === 4) data[to + 3] = raw[from + 3];
	}
	return sharp(data, { raw: { width, height, channels: size } });
}

// "Bip01" carries the whole body, but the files leave it out of the skeleton. The
// game moves bones much better than separate objects, so we add it.
function addHip(document) {
	const root = document.getRoot();
	const hip = root.listNodes().find((node) => node.getName() === 'Bip01');
	for (const node of root.listNodes()) if (node.getName() === 'Bip01 Footsteps') node.dispose();
	const m = hip.getWorldMatrix();
	// The inverse of a matrix that only turns and moves: turn back, then move back.
	const back = [m[0], m[4], m[8], 0, m[1], m[5], m[9], 0, m[2], m[6], m[10], 0];
	for (let i = 0; i < 3; i++) back.push(-(m[i * 4] * m[12] + m[i * 4 + 1] * m[13] + m[i * 4 + 2] * m[14]));
	back.push(1);
	const done = new Set(); // Several skins can share one list.
	for (const skin of root.listSkins()) {
		if (skin.listJoints().includes(hip)) continue; // A few people have it already.
		const matrices = skin.getInverseBindMatrices();
		if (!done.has(matrices)) matrices.setArray(new Float32Array([...matrices.getArray(), ...back]));
		done.add(matrices);
		skin.addJoint(hip).setSkeleton(null);
	}
}

// A second shape of the same body, fresh from the gym. The game blends toward it.
// In a bone's own space, X runs along the bone. That tells us which part of an arm
// a point belongs to, so a biceps is thickest in its middle.
const MUSCLES = [
	[/UpperArm$/, 0.044, 0.28], [/Forearm$/, 0.020, 0.24], [/Clavicle$/, 0.026, 0.16],
	[/Spine2$/, 0.026, 0.0], [/Spine1$/, 0.008, 0.0], [/Thigh$/, 0.012, 0.42],
];
function addPump(document) {
	const buffer = document.getRoot().listBuffers()[0];
	for (const node of document.getRoot().listNodes()) {
		if (!node.getSkin() || !node.getMesh()) continue;
		const joints = node.getSkin().listJoints();
		const matrices = node.getSkin().getInverseBindMatrices().getArray();
		for (const primitive of node.getMesh().listPrimitives()) {
			const [positions, normals, bones, weights] = ['POSITION', 'NORMAL', 'JOINTS_0', 'WEIGHTS_0'].map((name) => primitive.getAttribute(name));
			const count = positions.getCount();
			// Each point moves the way the body around it faces, averaged over a few
			// centimeters. So seams stay closed, and hoodie strings move along with the
			// chest instead of swelling up themselves.
			const NEAR = 0.045;
			const cells = new Map();
			const cellOf = (p) => p.map((v) => Math.floor(v / NEAR));
			const points = [];
			for (let i = 0; i < count; i++) {
				const p = positions.getElement(i, []);
				points.push([p, normals.getElement(i, [])]);
				const key = cellOf(p).join();
				if (!cells.has(key)) cells.set(key, []);
				cells.get(key).push(i);
			}
			const getOutward = (p) => {
				const sum = [0, 0, 0], [cx, cy, cz] = cellOf(p);
				for (let x = -1; x <= 1; x++) for (let y = -1; y <= 1; y++) for (let z = -1; z <= 1; z++) {
					for (const other of cells.get([cx + x, cy + y, cz + z].join()) ?? []) {
						const [q, n] = points[other];
						const weight = Math.max(0, 1 - Math.hypot(p[0] - q[0], p[1] - q[1], p[2] - q[2]) / NEAR);
						for (let k = 0; k < 3; k++) sum[k] += n[k] * weight;
					}
				}
				return sum;
			};
			const moved = new Float32Array(count * 3);
			for (let i = 0; i < count; i++) {
				const p = positions.getElement(i, []), b = bones.getElement(i, []), w = weights.getElement(i, []);
				let amount = 0;
				for (let k = 0; k < 4; k++) {
					const muscle = w[k] > 0 && MUSCLES.find(([name]) => name.test(joints[b[k]].getName()));
					if (!muscle) continue;
					const m = b[k] * 16;
					const along = matrices[m] * p[0] + matrices[m + 4] * p[1] + matrices[m + 8] * p[2] + matrices[m + 12];
					const t = Math.min(Math.max(along / (muscle[2] || 1), 0), 1);
					amount += w[k] * muscle[1] * (muscle[2] ? 0.35 + 0.65 * Math.sin(Math.PI * t) : 1);
				}
				const n = getOutward(p), length = Math.hypot(...n) || 1;
				for (let k = 0; k < 3; k++) moved[i * 3 + k] = n[k] / length * amount;
			}
			primitive.addTarget(document.createPrimitiveTarget('pump').setAttribute('POSITION',
				document.createAccessor().setType('VEC3').setArray(moved).setBuffer(buffer)));
		}
		node.getMesh().setWeights([0]).setExtras({ targetNames: ['pump'] });
	}
}

async function buildPerson(folder, name) {
	const id = folder.split('/').pop();
	const person = await readFbx(`Assets/Avatars/${folder}/Export/${id}.fbx`, name);
	const root = person.getRoot();
	for (const animation of root.listAnimations()) animation.dispose();
	addHip(person);
	const mesh = root.listMeshes()[0];
	for (const node of root.listNodes()) if (node.getMesh() === mesh) node.setName('Body');
	mesh.setName('Body');

	for (const material of root.listMaterials()) {
		const code = material.getName(); // Like "m022_head".
		const part = code.split('_').pop();
		const picture = async (kind, optional) => {
			const bytes = await download(`Assets/Avatars/${folder}/Textures/${code}_${kind}.tga`, optional);
			return bytes && readTga(bytes);
		};
		const see_through = part === 'opacity' || part === 'glasses';
		const texture = async (kind, size, optional) => {
			const image = await picture(kind, optional);
			if (!image) return null;
			const small = image.resize(size, size, { fit: 'fill' });
			const keep_alpha = see_through && kind === 'color';
			return person.createTexture(`${part}_${kind}`)
				.setMimeType(keep_alpha ? 'image/png' : 'image/jpeg')
				.setImage(await (keep_alpha ? small.png() : small.removeAlpha().jpeg({ quality: 88 })).toBuffer());
		};
		material.setName(part).setBaseColorFactor([1, 1, 1, 1]).setMetallicFactor(0).setRoughnessFactor(part === 'head' ? 0.62 : 0.85);
		material.setBaseColorTexture(await texture('color', see_through ? 512 : 1024, true));
		if (!see_through) material.setNormalTexture(await texture('normal', part === 'head' ? 512 : 1024, true));
		// Hair and glasses. MASK means each dot is either there or not, which is fast.
		if (see_through) material.setAlphaMode(part === 'glasses' ? 'BLEND' : 'MASK').setAlphaCutoff(0.45).setDoubleSided(true);
	}
	if (name === 'player') addPump(person);
	await person.transform(prune({ keepLeaves: true }), dedup(), unpartition());
	await io.write(path.join(OUTPUT, `${name}.glb`), person);
	console.log(name);
}

// A bone that never moves needs one moment, not hundreds. Calm movements are fine
// with every second moment: the game fills in the rest.
function simplify(times, values, size, step) {
	const still = values.every((value, i) => Math.abs(value - values[i % size]) < 0.0004);
	const picks = still ? [0] : [...times.keys()].filter((i) => i % step === 0 || i === times.length - 1);
	return [Float32Array.from(picks, (i) => times[i]),
		Float32Array.from(picks.flatMap((i) => [...values.subarray(i * size, (i + 1) * size)]))];
}

// The movements are spread over three folders.
async function findMove(file) {
	for (const folder of ['static', 'xy', 'xyz']) {
		const place = `Assets/Animations/all_animations_max_motextr_${folder}/${file}.max.fbx`;
		for (let attempt = 0; attempt < 4; attempt++) {
			const response = await fetch(SOURCE + place, { method: 'HEAD' }).catch(() => null);
			if (response?.ok) return place;
			if (response?.status === 404) break;
			await new Promise((done) => setTimeout(done, 1000));
		}
	}
	throw new Error(`there is no movement called ${file}`);
}

// One file with every movement, on the skeleton of one of the people.
async function buildMoves(kind, body) {
	const id = body.split('/').pop();
	const library = await readFbx(`Assets/Avatars/${body}/Export/${id}.fbx`, `body_${kind}`);
	const root = library.getRoot();
	for (const animation of root.listAnimations()) animation.dispose();
	addHip(library);
	for (const node of root.listNodes()) if (node.getMesh()) node.setName('Body');
	const bones = new Map(root.listNodes().map((node) => [node.getName(), node]));
	const buffer = root.listBuffers()[0];
	const paces = {};
	const clocks = new Map();
	const sources = await Promise.all(Object.entries(MOVES).map(async ([name, file]) => {
		return [name, await readFbx(await findMove(`${kind}_${file}`), `${kind}_${name}`)];
	}));
	for (const [name, source] of sources) {
		const animation = library.createAnimation(name);
		const walks = /^(walk|run|sprint|jog)/.test(name);
		const original = source.getRoot().listAnimations()[0];
		for (const channel of original.listChannels()) {
			const bone = channel.getTargetNode().getName();
			const kind_of_track = channel.getTargetPath();
			// Bones only turn. The hip bone is the one that also moves the whole body.
			const wanted = kind_of_track === 'rotation' || (kind_of_track === 'translation' && bone === 'Bip01');
			if (!wanted || FACE.test(bone) || !bones.has(bone)) continue;
			const times = channel.getSampler().getInput().getArray();
			const values = channel.getSampler().getOutput().getArray();
			const size = kind_of_track === 'rotation' ? 4 : 3;
			let count = times.length;
			while (count > 2 && times[count - 1] > LONGEST) count--;
			const kept = new Float32Array(values.subarray(0, count * size));
			if (bone === 'Bip01' && size === 3) {
				const end = times[count - 1];
				const speed = (kept[(count - 1) * 3 + 2] - kept[2]) / end;
				if (walks) paces[name] = Math.round(speed * 1000) / 1000;
				if (paces[name]) for (let i = 0; i < count; i++) kept[i * 3 + 2] -= speed * times[i];
			}
			const [key_times, key_values] = simplify(times.subarray(0, count), kept, size, walks ? 1 : 2);
			// Tracks with the same moments share one list of times.
			const id = `${name} ${key_times.length}`;
			if (!clocks.has(id)) clocks.set(id, library.createAccessor().setType('SCALAR').setArray(key_times).setBuffer(buffer));
			const input = clocks.get(id);
			const output = library.createAccessor().setType(size === 4 ? 'VEC4' : 'VEC3').setArray(key_values).setBuffer(buffer);
			const sampler = library.createAnimationSampler().setInput(input).setOutput(output).setInterpolation('LINEAR');
			animation.addSampler(sampler).addChannel(library.createAnimationChannel()
				.setTargetNode(bones.get(bone)).setTargetPath(kind_of_track).setSampler(sampler));
		}
	}
	for (const material of root.listMaterials()) material.setBaseColorTexture(null).setNormalTexture(null);
	await library.transform(prune({ keepLeaves: true }), unpartition());
	await io.write(path.join(OUTPUT, `moves_${kind}.glb`), library);
	console.log(`moves_${kind}`, paces);
	return paces;
}

// Animals have one picture each, and no movements. scripts/life moves them.
async function buildAnimal(folder, texture) {
	const name = folder.replace(/_01$/, '').toLowerCase();
	const animal = await readFbx(`Assets/Animals/${folder}/Export/${folder}.fbx`, name);
	const colors = readTga(await download(`Assets/Animals/${folder}/Textures/${texture}_color.tga`));
	const image = await colors.removeAlpha().resize(512, 512, { fit: 'fill' }).jpeg({ quality: 88 }).toBuffer();
	const picture = animal.createTexture('color').setImage(image).setMimeType('image/jpeg');
	for (const material of animal.getRoot().listMaterials()) {
		material.setBaseColorTexture(picture).setBaseColorFactor([1, 1, 1, 1]).setRoughnessFactor(0.9).setMetallicFactor(0).setAlphaMode('OPAQUE');
	}
	for (const animation of animal.getRoot().listAnimations()) animation.dispose();
	await animal.transform(prune({ keepLeaves: true }), unpartition());
	await io.write(path.join(OUTPUT, `${name}.glb`), animal);
	console.log(name);
}

if (system === 'Linux' || system === 'Darwin') await chmod(converter, 0o755);
await mkdir(OUTPUT, { recursive: true });
try {
	if (!only || only === 'animals') await Promise.all(Object.entries(ANIMALS).map((animal) => buildAnimal(...animal)));
	const jobs = only === 'moves' || only === 'animals' ? [] : [[PLAYER, 'player'], ...PEOPLE.map((folder) => [folder, folder.split('/').pop().toLowerCase()])];
	// "npm run build -- sports_male_04" makes just that person.
	const chosen = jobs.filter(([, name]) => name === only);
	if (chosen.length) jobs.splice(0, jobs.length, ...chosen);
	const worker = async () => { for (let job; (job = jobs.shift());) await buildPerson(...job); };
	await Promise.all(Array.from({ length: 5 }, worker));
	if (!only || only === 'moves') {
		const [m, f] = await Promise.all([buildMoves('m', PLAYER), buildMoves('f', 'Adults/Female_Adult_08')]);
		// How fast each walk really goes, in meters per second. It keeps feet from sliding.
		await writeFile(path.join(OUTPUT, 'paces.json'), `${JSON.stringify({ m, f }, null, '\t')}\n`);
	}
	await writeFile(path.join(OUTPUT, 'LICENSE.txt'), await download('LICENSE.md'));
} finally {
	// A leftover temporary file is no problem, and must not hide a real error.
	await rm(temporary, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }).catch(() => {});
}
