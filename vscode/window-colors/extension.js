// Gives the icon strip (activity bar) and the border of every window their own dark shade, so that windows are easy to tell apart.
// VS Code can store a color per window only in the project itself: in .vscode/settings.json or in the .code-workspace file.
const vscode = require("vscode");
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const KEY = "workbench.colorCustomizations";
const ICONS = "#e3dedd"; // the cursor color of Spacemacs

/** A color from the OKLCH color space as hex. There, all hues look equally light. */
function oklch(lightness, chroma, hue) {
  const a = chroma * Math.cos((hue * Math.PI) / 180);
  const b = chroma * Math.sin((hue * Math.PI) / 180);
  const l = (lightness + 0.3963377774 * a + 0.2158037573 * b) ** 3;
  const m = (lightness - 0.1055613458 * a - 0.0638541728 * b) ** 3;
  const s = (lightness - 0.0894841775 * a - 1.291485548 * b) ** 3;
  const rgb = [
    4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
    -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
    -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s,
  ];
  // A screen can't show every color. Then take a less intense one of the same hue.
  if (rgb.some((v) => v < -0.0001 || v > 1.0001)) return oklch(lightness, chroma - 0.002, hue);
  const hex = (v) => Math.round(255 * (v <= 0.0031308 ? 12.92 * v : 1.055 * v ** (1 / 2.4) - 0.055));
  return "#" + rgb.map((v) => hex(v).toString(16).padStart(2, "0")).join("");
}

/**
 * The colors for shade number n: 36 dark shades around the rainbow. The model is #5d4d7a, the purple that Spacemacs uses
 * for borders and active bars: the same muted tone in 12 hues, then 12 lighter and 12 darker ones in between.
 * Shades that follow each other are far apart.
 */
const COUNT = 36;
function colors(n) {
  const tone = Math.floor(n / 12) % 3;
  const shade = oklch([0.47, 0.54, 0.4][tone], [0.095, 0.1, 0.085][tone], ((n * 5) % 12) * 30 + tone * 10 + 302);
  return {
    "activityBar.background": shade,
    "activityBar.foreground": ICONS,
    "activityBar.inactiveForeground": ICONS + "b8",
    "activityBar.activeBorder": ICONS,
    "activityBarBadge.background": "#212026",
    "activityBarBadge.foreground": ICONS,
    "window.activeBorder": shade,
    "window.inactiveBorder": shade + "90",
  };
}

function git(folder, ...args) {
  try {
    const options = { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], timeout: 5000 };
    return execFileSync("git", ["-C", folder, ...args], options).trim();
  } catch {
    return null; // no git, no repository, or the answer is "no"
  }
}

async function activate(context) {
  const file = vscode.workspace.workspaceFile;
  const place = file ?? vscode.workspace.workspaceFolders?.[0]?.uri;
  const id = place?.toString();
  const numbers = context.globalStorageUri.fsPath;
  // The file that VS Code writes the color to, and its folder
  const settings = place && (file ? file.fsPath : path.join(place.fsPath, ".vscode", "settings.json"));
  const folder = settings && path.dirname(settings);
  const current = () => vscode.workspace.getConfiguration().inspect(KEY)?.workspaceValue ?? {};
  const write = (value) =>
    vscode.workspace.getConfiguration().update(KEY, value, vscode.ConfigurationTarget.Workspace);

  /** Take number n for this workspace. Each number is a file, so two windows that open together never get the same. */
  function take(n) {
    fs.mkdirSync(numbers, { recursive: true });
    try {
      fs.writeFileSync(path.join(numbers, String(n)), id, { flag: "wx" });
      return true;
    } catch (error) {
      if (error.code !== "EEXIST") throw error;
      return false;
    }
  }

  function newNumber() {
    let n = 0;
    while (!take(n)) n++;
    return n;
  }

  /**
   * VS Code can't store a color for a window without a folder. So such a window gets a workspace without folders,
   * in the place where VS Code keeps its unnamed workspaces. It deletes them when the window closes.
   */
  function emptyWorkspace() {
    fs.mkdirSync(numbers, { recursive: true });
    const counter = path.join(numbers, "next");
    let n = fs.existsSync(counter) ? Number(fs.readFileSync(counter, "utf8")) : 0;
    for (let i = 0; i < COUNT && fs.existsSync(path.join(numbers, String(n % COUNT))); i++) n++;
    fs.writeFileSync(counter, String((n + 1) % COUNT));
    const home = path.join(numbers, "..", "..", "..", "Workspaces", String(Date.now()));
    fs.mkdirSync(home, { recursive: true });
    fs.writeFileSync(path.join(home, "workspace.json"), JSON.stringify({ folders: [], settings: { [KEY]: colors(n % COUNT) } }));
    return [{ workspaceUri: vscode.Uri.file(path.join(home, "workspace.json")) }];
  }
  const open = (options) => vscode.commands.executeCommand("_files.windowOpen", emptyWorkspace(), options);

  /** The number this workspace had before, or undefined. */
  function oldNumber() {
    const files = fs.existsSync(numbers) ? fs.readdirSync(numbers) : [];
    return files.find((n) => fs.readFileSync(path.join(numbers, n), "utf8") === id);
  }

  async function paint(n) {
    const isNew = settings && !fs.existsSync(settings);
    await write({ ...current(), ...colors(Number(n)) });
    await context.workspaceState.update("off", undefined);
    // Keep a new settings file out of "git status". This entry stays on this computer.
    if (isNew && fs.existsSync(settings) && git(folder, "check-ignore", settings) === null) {
      const exclude = git(folder, "rev-parse", "--path-format=absolute", "--git-path", "info/exclude");
      const inside = git(folder, "rev-parse", "--show-prefix");
      if (exclude) {
        fs.mkdirSync(path.dirname(exclude), { recursive: true });
        fs.appendFileSync(exclude, `\n# added by the VS Code extension "Window Colors"\n/${inside}settings.json\n`);
      }
    }
  }

  context.subscriptions.push(vscode.commands.registerCommand("windowColors.newWindow", () => open({ forceNewWindow: true })));
  const command = (name, action) =>
    context.subscriptions.push(
      vscode.commands.registerCommand(name, () =>
        id ? action() : vscode.window.showInformationMessage("Open a folder first. An empty window cannot store a color.")
      )
    );
  command("windowColors.next", () => paint(newNumber()));
  command("windowColors.remove", async () => {
    const rest = Object.fromEntries(Object.entries(current()).filter(([name]) => !(name in colors(0))));
    await write(Object.keys(rest).length ? rest : undefined);
    await context.workspaceState.update("off", true);
  });

  async function start() {
    if (context.workspaceState.get("off")) return;
    const shade = current()["activityBar.background"];
    if (shade) {
      // It has a color already. If it is one of ours, for example after a reinstall, keep its number from new windows.
      const n = Array.from({ length: COUNT }, (_, i) => i).find((i) => colors(i)["activityBar.background"] === shade);
      if (n !== undefined && oldNumber() === undefined) take(n);
      return;
    }
    if (git(folder, "ls-files", "--error-unmatch", settings) !== null) {
      const question = "This project keeps its VS Code settings in git. Give the window a color anyway?";
      const answer = await vscode.window.showInformationMessage(question, "Yes", "Not here");
      if (answer !== "Yes") return answer && context.workspaceState.update("off", true);
    }
    // A folder that can't be written to, for example /etc, keeps the color of the theme.
    await paint(oldNumber() ?? newNumber()).catch((error) => console.error("Window Colors:", error.message));
  }

  // An empty window that VS Code opened by itself keeps the color of the theme. Giving it a shade would mean loading it
  // a second time, which takes over two seconds. Ctrl+Shift+N and the application menu choose the shade before they open it.
  if (!id) return;
  // git can run programs that a folder brings along. So a folder that you don't trust yet gets its color later.
  if (vscode.workspace.isTrusted) return start();
  context.subscriptions.push(vscode.workspace.onDidGrantWorkspaceTrust(start));
}

module.exports = { activate, colors, COUNT };
