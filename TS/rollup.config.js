 // https://www.typescriptlang.org/docs/handbook/tsconfig-json.html
import typescript from '@rollup/plugin-typescript';

// npm install && npm install --global rollup && npm run build

export default {
	input: 'src/index.ts',
	plugins: [typescript()],
	output: {
		file: 'dist/CYLJSBridgeAJAXProtocolHook.js',
		format: 'umd',
		name: "CYLJSBridge",
		amd: {
			id: 'lib/fetch.js',
			name: "CYLFetch",
		}
	}
};