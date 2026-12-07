// This app lives in an npm workspace (see ../../package.json) and imports
// @bingoquests/domain from ../../packages/domain, so Metro needs to watch the
// whole monorepo and resolve node_modules at the workspace root, not just
// here. See https://docs.expo.dev/guides/monorepos/.
const { getDefaultConfig } = require("expo/metro-config");
const path = require("path");

const projectRoot = __dirname;
const workspaceRoot = path.resolve(projectRoot, "../..");

const config = getDefaultConfig(projectRoot);

config.watchFolders = [workspaceRoot];
config.resolver.nodeModulesPaths = [
  path.resolve(projectRoot, "node_modules"),
  path.resolve(workspaceRoot, "node_modules"),
];

module.exports = config;
