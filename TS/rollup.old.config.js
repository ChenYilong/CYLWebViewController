import typescript from '@rollup/plugin-typescript';

// npm install && npm install --global rollup && npm run buildold

export default {
	input: 'src/indexold.ts',
	plugins: [typescript()],
	output: {
		file: 'dist/CYLJSBridgeAJAXHook.js',
		format: 'umd',
		name: "CYLJSBridge",
		amd: {
			id: 'lib/fetch.js',
			name: "CYLFetch",
		}
	}
};