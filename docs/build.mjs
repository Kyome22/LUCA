import { cpSync, existsSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const projectName = "ProjectName";
const rootDirectory = dirname(dirname(fileURLToPath(import.meta.url)));
const resourcesDirectory = join(rootDirectory, "Sources/LUCAKit/Resources");
const examplesDirectory = join(rootDirectory, "docs/examples");
const siteDirectory = join(rootDirectory, "docs/site");
const outputDirectory = join(rootDirectory, "_site");

const readText = (path) => readFileSync(path, "utf8");

const extract = (path, pattern) => {
  const match = readText(join(rootDirectory, path)).match(pattern);
  if (!match) throw new Error(`${path} does not match ${pattern}`);
  return match[1];
};

const listFiles = (directory) =>
  readdirSync(directory, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile() && entry.name !== ".DS_Store")
    .map((entry) => relative(directory, join(entry.parentPath, entry.name)));

const platformVersion = (platform) =>
  extract("Sources/LUCAKit/Platform.swift", new RegExp(`case \\.${platform}: "(\\.${platform}\\(\\.v\\d+\\))"`));

const generatedProject = (platform) => {
  const files = new Map();
  for (const path of listFiles(join(resourcesDirectory, "LocalPackage"))) {
    files.set(`LocalPackage/${path}`, readText(join(resourcesDirectory, "LocalPackage", path)));
  }
  files.set(
    "LocalPackage/Sources/Model/AppDelegate.swift",
    readText(join(resourcesDirectory, `AppDelegate-${platform}.swift`)),
  );
  files.set(
    "LocalPackage/Package.swift",
    files.get("LocalPackage/Package.swift").replaceAll("PLATFORM_VERSION", platformVersion(platform)),
  );
  files.set(
    `${projectName}/${projectName}App.swift`,
    readText(join(resourcesDirectory, `App-${platform}`, "PROJECT_NAME.swift")).replaceAll("PROJECT_NAME", projectName),
  );
  return files;
};

const projects = { iOS: generatedProject("iOS"), macOS: generatedProject("macOS") };
const examples = new Map(listFiles(examplesDirectory).map((path) => [path, readText(join(examplesDirectory, path))]));

const codeBlock = (path, source) => {
  if (source === undefined) throw new Error(`Unknown source file: ${path}`);
  return `\`\`\`swift:${path}\n${source.trimEnd()}\n\`\`\``;
};

const renderTree = (paths) => {
  const root = new Map();
  for (const path of paths) {
    let directory = root;
    for (const name of path.split("/")) {
      if (!directory.has(name)) directory.set(name, new Map());
      directory = directory.get(name);
    }
  }
  const renderDirectory = (directory, indent) => {
    const entries = [...directory].sort(
      ([leftName, leftChildren], [rightName, rightChildren]) =>
        (rightChildren.size > 0) - (leftChildren.size > 0) || leftName.localeCompare(rightName, "en"),
    );
    return entries.flatMap(([name, children], index) => {
      const isLast = index === entries.length - 1;
      return [
        `${indent}${isLast ? "└── " : "├── "}${name}`,
        ...renderDirectory(children, `${indent}${isLast ? "    " : "│   "}`),
      ];
    });
  };
  return [".", ...renderDirectory(root, "")].join("\n");
};

const projectTree = renderTree([
  ...projects.iOS.keys(),
  `${projectName}/Assets.xcassets`,
  `${projectName}/TestPlan.xctestplan`,
  `${projectName}.xcodeproj`,
]);

const directives = {
  template: (path, platform = "iOS") => codeBlock(path, projects[platform].get(path)),
  example: (path) => codeBlock(path, examples.get(path)),
  tree: () => `\`\`\`text\n${projectTree}\n\`\`\``,
  version: () => extract("Sources/LUCA/main.swift", /version: "([^"]+)"/),
  swift: () => extract("Sources/LUCAKit/Resources/LocalPackage/Package.swift", /swift-tools-version: (\S+)/),
  ios: () => extract("Sources/LUCAKit/Resources/project-ios.yml", /deploymentTarget: "([^"]+)"/),
  macos: () => extract("Sources/LUCAKit/Resources/project-macos.yml", /deploymentTarget: "([^"]+)"/),
};

const expandDirectives = (markdown) =>
  markdown.replace(/\{\{(.+?)\}\}/g, (_, directive) => {
    const [name, ...parameters] = directive.trim().split(/\s+/);
    if (!Object.hasOwn(directives, name)) throw new Error(`Unknown directive: ${name}`);
    return directives[name](...parameters);
  });

if (existsSync(outputDirectory)) rmSync(outputDirectory, { recursive: true });
cpSync(siteDirectory, outputDirectory, { recursive: true });
for (const path of listFiles(siteDirectory).filter((path) => path.endsWith(".md"))) {
  writeFileSync(join(outputDirectory, path), expandDirectives(readText(join(siteDirectory, path))));
}
