#!/usr/bin/env node
// 1t-code 架构文档与离线 HTML 校验脚本
// 仅使用 Node 内置模块；运行：node docs/architecture/tools/verify.mjs
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ARCH = path.resolve(HERE, ".."); // docs/architecture
const ROOT = path.resolve(ARCH, "..", ".."); // 仓库根目录

// ---------- 结果收集 ----------
const results = [];
let passed = 0;
let failed = 0;
function check(group, name, cond, detail) {
  const ok = !!cond;
  if (ok) passed++;
  else failed++;
  results.push({ group, name, ok, detail });
  const mark = ok ? "PASS" : "FAIL";
  console.log(`[${mark}] ${group} :: ${name}${!ok && detail ? " — " + detail : ""}`);
}

// ---------- 固定注册表（SPEC A） ----------
const REGISTRY = [
  { id: "D01", slug: "D01-shell-ui", name: "外壳与工作台 UI", layer: "presentation" },
  { id: "D02", slug: "D02-chat-models", name: "对话与模型", layer: "presentation" },
  { id: "D03", slug: "D03-kernel-collab", name: "内核与协作", layer: "logic" },
  { id: "D04", slug: "D04-ide-editor", name: "IDE 与编辑器", layer: "logic" },
  { id: "D05", slug: "D05-terminal-native", name: "终端与原生", layer: "native" },
  { id: "D06", slug: "D06-remote-network", name: "远程与网络", layer: "runtime" },
  { id: "D07", slug: "D07-browser-debug", name: "浏览器与调试", layer: "logic" },
  { id: "D08", slug: "D08-platform-data", name: "平台与数据", layer: "infra" },
  { id: "D09", slug: "D09-engine-host", name: "引擎与内核宿主", layer: "runtime" },
  { id: "D10", slug: "D10-build-release", name: "构建与发布", layer: "infra" },
];
const REG_BY_ID = new Map(REGISTRY.map((r) => [r.id, r]));
const FLOW_DOC = "D11-cross-flows";

// 固定依赖表（SPEC A）
const DEP_TABLE = {
  D01: ["D02", "D03", "D04", "D05", "D06", "D07", "D08"],
  D02: ["D01", "D03", "D04", "D05", "D06", "D07", "D08"],
  D03: ["D01", "D02", "D04", "D06", "D07", "D08"],
  D04: ["D01", "D02", "D03", "D05", "D06", "D07", "D08"],
  D05: ["D01", "D03", "D06"],
  D06: ["D02", "D03", "D04", "D08", "D09"],
  D07: ["D02", "D03", "D04", "D08", "D09"],
  D08: ["D02", "D03", "D06", "D10"],
  D09: ["D06", "D07", "D08", "D10"],
  D10: ["D01", "D02", "D03", "D04", "D05", "D06", "D07", "D08", "D09"],
};

// 章节关键字（SPEC C：7 个固定章节）
const CHAPTERS = [
  { no: 1, title: "概述与职责" },
  { no: 2, title: "范围" },
  { no: 3, title: "关键文件" },
  { no: 4, title: "核心组件与数据流" },
  { no: 5, title: "依赖关系" },
  { no: 6, title: "扩展点与风险" },
  { no: 7, title: "交互流程" },
];

const PATH_PREFIXES = [
  "lib/", "packages/", "kernels/", "assets/", "windows/", "linux/", "macos/",
  "web/", "tool/", "scripts/", ".github/", "site/", "browser_extension/",
  "docs/", "test/", "examples/",
];

const DOMAIN_FILES = REGISTRY.map((r) => `${r.slug}.js`);
const EXPECTED_SCRIPTS = [
  ...REGISTRY.map((r) => `data/${r.slug}.js`),
  "data/D11-flows.js",
  "data/manifest.js",
  "app.js",
];

const rel = (abs) => path.relative(ROOT, abs).replace(/\\/g, "/");
function existsNonEmpty(p) {
  try {
    const st = fs.statSync(p);
    return st.isFile() && st.size > 0;
  } catch {
    return false;
  }
}
function relExists(p) {
  try {
    return fs.existsSync(path.resolve(ROOT, p));
  } catch {
    return false;
  }
}
function relIsFile(p) {
  try {
    return fs.statSync(path.resolve(ROOT, p)).isFile();
  } catch {
    return false;
  }
}
const isStr = (v) => typeof v === "string" && v.trim().length > 0;

// ========== 1. 文件存在且非空 ==========
const G_FILES = "A1 文件存在";
const requiredFiles = [
  ...REGISTRY.map((r) => `docs/architecture/domains/${r.slug}.md`),
  `docs/architecture/domains/${FLOW_DOC}.md`,
  ...REGISTRY.map((r) => `docs/architecture/data/${r.slug}.js`),
  "docs/architecture/data/D11-flows.js",
  "docs/architecture/data/manifest.js",
  "docs/architecture/index.html",
  "docs/architecture/style.css",
  "docs/architecture/app.js",
  "docs/architecture/tools/verify.mjs",
];
for (const f of requiredFiles) {
  check(G_FILES, `${f} 存在且非空`, existsNonEmpty(path.resolve(ROOT, f)));
}

// ========== 2. JS 语法检查（vm 编译） ==========
const G_SYNTAX = "A2 JS 语法";
const allJs = [
  ...REGISTRY.map((r) => `docs/architecture/data/${r.slug}.js`),
  "docs/architecture/data/D11-flows.js",
  "docs/architecture/data/manifest.js",
  "docs/architecture/app.js",
];
for (const f of allJs) {
  const abs = path.resolve(ROOT, f);
  let ok = false;
  let detail = "";
  try {
    const src = fs.readFileSync(abs, "utf8");
    if (src.charCodeAt(0) === 0xfeff) {
      detail = "含 UTF-8 BOM";
    } else {
      new vm.Script(src, { filename: f });
      ok = true;
    }
  } catch (e) {
    detail = e.message;
  }
  check(G_SYNTAX, `${f} 语法合法`, ok, detail);
}

// ========== 3. index.html 静态检查 ==========
const G_HTML = "A6 index.html";
let html = "";
try {
  html = fs.readFileSync(path.resolve(ARCH, "index.html"), "utf8");
} catch {
  html = "";
}
check(G_HTML, "index.html 可读取", html.length > 0);
check(
  G_HTML,
  "无 http(s) 外链（src/href/url/import）",
  !/(?:src|href)\s*=\s*["']\s*https?:\/\//i.test(html) && !/https?:\/\//i.test(html),
  (html.match(/https?:\/\/[^\s"']+/i) || [""])[0]
);
check(G_HTML, '无 type="module"', !/type\s*=\s*["']module["']/i.test(html));
check(G_HTML, "无 fetch(/XMLHttpRequest", !/\bfetch\s*\(|XMLHttpRequest/.test(html));
const scriptSrcs = [...html.matchAll(/<script\b[^>]*\bsrc\s*=\s*["']([^"']+)["'][^>]*>/gi)].map((m) => m[1]);
check(
  G_HTML,
  "脚本顺序 D01..D10 → D11-flows → manifest → app.js",
  JSON.stringify(scriptSrcs) === JSON.stringify(EXPECTED_SCRIPTS),
  JSON.stringify(scriptSrcs)
);
check(G_HTML, "无内联 script（全部外部加载）", !/<script\b(?![^>]*\bsrc\s*=)[^>]*>/i.test(html));
check(
  G_HTML,
  "不使用内联事件属性（onclick 等）",
  !/\son[a-z]+\s*=\s*["']/i.test(html.replace(/<script[\s\S]*?<\/script>/gi, ""))
);

// ========== 4. app.js 静态检查 ==========
const G_APP = "A7 app.js";
let appSrc = "";
try {
  appSrc = fs.readFileSync(path.resolve(ARCH, "app.js"), "utf8");
} catch {
  appSrc = "";
}
check(G_APP, "app.js 可读取", appSrc.length > 0);
check(G_APP, "无 fetch(", !/\bfetch\s*\(/.test(appSrc));
check(G_APP, "无 XMLHttpRequest", !/XMLHttpRequest/.test(appSrc));
check(G_APP, "无 .innerHTML = 拼接", !/\.innerHTML\s*=/.test(appSrc));
check(G_APP, "无 import/export", !/^\s*(?:import|export)\s/m.test(appSrc));
check(G_APP, "使用 createElementNS（SVG）", /createElementNS\s*\(/.test(appSrc));
check(G_APP, "使用 textContent", /\.textContent\b/.test(appSrc));

// ========== 5. 沙箱按序加载数据 ==========
const G_LOAD = "沙箱加载";
const sandbox = { window: {} };
vm.createContext(sandbox);
const loadOrder = [
  ...REGISTRY.map((r) => `docs/architecture/data/${r.slug}.js`),
  "docs/architecture/data/D11-flows.js",
  "docs/architecture/data/manifest.js",
];
let loadOk = true;
let loadErr = "";
for (const f of loadOrder) {
  try {
    const src = fs.readFileSync(path.resolve(ROOT, f), "utf8");
    vm.runInContext(src, sandbox, { filename: f, timeout: 5000 });
  } catch (e) {
    loadOk = false;
    loadErr = `${f}: ${e.message}`;
    break;
  }
}
check(G_LOAD, "按 index.html 顺序沙箱加载 data/*.js", loadOk, loadErr);
const win = sandbox.window || {};
const DOMAINS = Array.isArray(win.ARCH_DOMAINS) ? win.ARCH_DOMAINS : [];
const FLOWS = Array.isArray(win.ARCH_FLOWS) ? win.ARCH_FLOWS : [];
const META = win.ARCH_META && typeof win.ARCH_META === "object" ? win.ARCH_META : null;
check(G_LOAD, "window 仅暴露 ARCH_DOMAINS/ARCH_FLOWS/ARCH_META", (() => {
  const keys = Object.keys(win).sort();
  return JSON.stringify(keys) === JSON.stringify(["ARCH_DOMAINS", "ARCH_FLOWS", "ARCH_META"]);
})(), JSON.stringify(Object.keys(win)));

// ========== 6. ARCH_DOMAINS 校验 ==========
const G_DOM = "A3 ARCH_DOMAINS";
check(G_DOM, "恰 10 条", DOMAINS.length === 10, `实际 ${DOMAINS.length}`);
const domIds = DOMAINS.map((d) => d && d.id);
check(G_DOM, "id 唯一", new Set(domIds).size === domIds.length, JSON.stringify(domIds));
check(
  G_DOM,
  "顺序固定为 D01..D10",
  JSON.stringify(domIds) === JSON.stringify(REGISTRY.map((r) => r.id)),
  JSON.stringify(domIds)
);

for (const reg of REGISTRY) {
  const d = DOMAINS.find((x) => x && x.id === reg.id);
  const tag = `${reg.id}`;
  if (!d) {
    check(G_DOM, `${tag} 存在`, false, "缺失");
    continue;
  }
  check(G_DOM, `${tag} slug 正确`, d.slug === reg.slug, String(d.slug));
  check(G_DOM, `${tag} layer 正确`, d.layer === reg.layer, String(d.layer));
  check(G_DOM, `${tag} name 正确`, d.name === reg.name, String(d.name));
  check(G_DOM, `${tag} summary 非空`, isStr(d.summary));
  check(
    G_DOM,
    `${tag} paths 1–8 项`,
    Array.isArray(d.paths) && d.paths.length >= 1 && d.paths.length <= 8,
    Array.isArray(d.paths) ? `实际 ${d.paths.length}` : "非数组"
  );
  if (Array.isArray(d.paths)) {
    const badPaths = d.paths.filter((p) => typeof p !== "string" || !relExists(p));
    check(G_DOM, `${tag} paths 全部存在`, badPaths.length === 0, badPaths.join(", "));
  }
  check(
    G_DOM,
    `${tag} responsibilities 3–6 条`,
    Array.isArray(d.responsibilities) &&
      d.responsibilities.length >= 3 &&
      d.responsibilities.length <= 6 &&
      d.responsibilities.every(isStr),
    Array.isArray(d.responsibilities) ? `实际 ${d.responsibilities.length}` : "非数组"
  );
  check(
    G_DOM,
    `${tag} keyFiles 8–15 条`,
    Array.isArray(d.keyFiles) && d.keyFiles.length >= 8 && d.keyFiles.length <= 15,
    Array.isArray(d.keyFiles) ? `实际 ${d.keyFiles.length}` : "非数组"
  );
  if (Array.isArray(d.keyFiles)) {
    const badKf = d.keyFiles.filter(
      (k) => !k || typeof k.path !== "string" || !relIsFile(k.path) || !isStr(k.role)
    );
    check(G_DOM, `${tag} keyFiles path 均为真实文件且 role 非空`, badKf.length === 0, badKf.map((k) => k && k.path).join(", "));
  }
  const deps = Array.isArray(d.dependencies) ? d.dependencies : [];
  const expectedDeps = DEP_TABLE[reg.id];
  check(
    G_DOM,
    `${tag} dependencies 严格等于固定依赖表`,
    JSON.stringify(deps) === JSON.stringify(expectedDeps),
    `实际 ${JSON.stringify(deps)} 期望 ${JSON.stringify(expectedDeps)}`
  );
  check(G_DOM, `${tag} dependencies 无重复`, new Set(deps).size === deps.length);
  check(G_DOM, `${tag} dependencies 无自环`, !deps.includes(reg.id));
  check(
    G_DOM,
    `${tag} dependencies 均 ∈ D01..D10`,
    deps.every((x) => REG_BY_ID.has(x))
  );
  check(
    G_DOM,
    `${tag} components 3–8 条`,
    Array.isArray(d.components) &&
      d.components.length >= 3 &&
      d.components.length <= 8 &&
      d.components.every((c) => c && isStr(c.name) && isStr(c.desc)),
    Array.isArray(d.components) ? `实际 ${d.components.length}` : "非数组"
  );
  check(
    G_DOM,
    `${tag} stats.files 为正整数`,
    d.stats && Number.isInteger(d.stats.files) && d.stats.files > 0,
    d.stats ? String(d.stats.files) : "缺失 stats"
  );
}

// ========== 7. ARCH_FLOWS 校验 ==========
const G_FLOW = "A4 ARCH_FLOWS";
check(G_FLOW, "恰 8 条", FLOWS.length === 8, `实际 ${FLOWS.length}`);
const flowIds = FLOWS.map((f) => f && f.id);
check(G_FLOW, "id 唯一", new Set(flowIds).size === flowIds.length, JSON.stringify(flowIds));
check(
  G_FLOW,
  "id 连续为 F01..F08",
  JSON.stringify(flowIds) === JSON.stringify(["F01", "F02", "F03", "F04", "F05", "F06", "F07", "F08"]),
  JSON.stringify(flowIds)
);
for (const f of FLOWS) {
  const id = f && f.id ? f.id : "(unknown)";
  check(G_FLOW, `${id} name 非空`, isStr(f && f.name));
  check(G_FLOW, `${id} desc 非空`, isStr(f && f.desc));
  const steps = f && Array.isArray(f.steps) ? f.steps : [];
  check(G_FLOW, `${id} steps 4–12 步`, steps.length >= 4 && steps.length <= 12, `实际 ${steps.length}`);
  check(G_FLOW, `${id} step.from 均 ∈ D01..D10`, steps.every((s) => s && REG_BY_ID.has(s.from)));
  check(G_FLOW, `${id} step.to 均 ∈ D01..D10`, steps.every((s) => s && REG_BY_ID.has(s.to)));
  check(G_FLOW, `${id} step.label 非空`, steps.every((s) => s && isStr(s.label)));
  check(
    G_FLOW,
    `${id} step.fromLabel/toLabel（如有）为字符串`,
    steps.every((s) => !s || s.fromLabel === undefined || typeof s.fromLabel === "string")
  );
}

// ========== 8. ARCH_META 校验 ==========
const G_META = "A5 ARCH_META";
check(G_META, "ARCH_META 存在", !!META);
if (META) {
  check(G_META, "schemaVersion === 1", META.schemaVersion === 1, String(META.schemaVersion));
  check(G_META, 'generatedAt === "2026-12-29"', META.generatedAt === "2026-12-29", String(META.generatedAt));
  check(G_META, 'title === "1t-code 架构图"', META.title === "1t-code 架构图", String(META.title));
  check(G_META, "subtitle 非空", isStr(META.subtitle));
  check(
    G_META,
    "layers 恰为 presentation/logic/runtime/native/infra",
    JSON.stringify(META.layers) ===
      JSON.stringify(["presentation", "logic", "runtime", "native", "infra"]),
    JSON.stringify(META.layers)
  );

  const md = Array.isArray(META.domains) ? META.domains : [];
  check(G_META, "domains 恰 10 条", md.length === 10, `实际 ${md.length}`);
  check(
    G_META,
    "domains id 顺序固定 D01..D10",
    JSON.stringify(md.map((d) => d && d.id)) === JSON.stringify(REGISTRY.map((r) => r.id)),
    JSON.stringify(md.map((d) => d && d.id))
  );
  for (let i = 0; i < REGISTRY.length; i++) {
    const reg = REGISTRY[i];
    const m = md[i];
    const d = DOMAINS[i];
    const tag = `meta.domains[${reg.id}]`;
    if (!m) {
      check(G_META, `${tag} 存在`, false, "缺失");
      continue;
    }
    const okFields =
      m.id === reg.id &&
      m.slug === reg.slug &&
      m.name === reg.name &&
      m.layer === reg.layer &&
      m.files === (d && d.stats && d.stats.files) &&
      m.doc === `domains/${reg.slug}.md` &&
      m.data === `data/${reg.slug}.js`;
    check(
      G_META,
      `${tag} 与数据一致（id/slug/name/layer/files/doc/data）`,
      okFields,
      JSON.stringify(m)
    );
    check(G_META, `${tag} doc 相对路径存在`, typeof m.doc === "string" && existsNonEmpty(path.resolve(ARCH, m.doc)), String(m.doc));
    check(G_META, `${tag} data 相对路径存在`, typeof m.data === "string" && existsNonEmpty(path.resolve(ARCH, m.data)), String(m.data));
  }

  const mf = Array.isArray(META.flows) ? META.flows : [];
  check(G_META, "flows 恰 8 条", mf.length === 8, `实际 ${mf.length}`);
  for (let i = 0; i < Math.max(mf.length, FLOWS.length); i++) {
    const fm = mf[i];
    const f = FLOWS[i];
    const id = (f && f.id) || (fm && fm.id) || `#${i}`;
    const ok =
      !!fm &&
      !!f &&
      fm.id === f.id &&
      fm.name === f.name &&
      fm.stepCount === (Array.isArray(f.steps) ? f.steps.length : -1);
    check(G_META, `meta.flows[${id}] 与数据一致（id/name/stepCount）`, ok, JSON.stringify(fm));
  }
  const sumFiles = DOMAINS.reduce(
    (a, d) => a + (d && d.stats && Number.isInteger(d.stats.files) ? d.stats.files : 0),
    0
  );
  check(
    G_META,
    "totals 正确（domains=10, flows=8, files=sum）",
    META.totals &&
      META.totals.domains === 10 &&
      META.totals.flows === 8 &&
      META.totals.files === sumFiles,
    JSON.stringify(META.totals) + ` 期望 files=${sumFiles}`
  );
}

// ========== 9. 文档校验 ==========
const G_DOC = "A8 领域文档";
const G_D11 = "A8 D11 流程文档";

const allDocs = [...REGISTRY.map((r) => `domains/${r.slug}.md`), `domains/${FLOW_DOC}.md`];
const DELETED_REFS = ["lib/workmode", "assets/workmode", "docs/features/work-mode"];

function extractPaths(md) {
  const refs = new Set();
  for (const m of md.matchAll(/`([^`\n]+)`/g)) {
    let s = m[1].trim();
    s = s.replace(/:(\d+)(-\d+)?\b.*$/, "").replace(/[（(].*$/, "").trim();
    if (!PATH_PREFIXES.some((p) => s.startsWith(p))) continue;
    if (/[*?{}…\s]/.test(s)) continue; // 通配符/占位符/含空格
    if (s.endsWith("/")) continue; // 纯目录引用规范化为文件/目录路径
    if (s.includes("…") || s.includes("<") || s.includes(">")) continue;
    refs.add(s);
  }
  return [...refs];
}

for (const docRel of allDocs) {
  const abs = path.resolve(ARCH, docRel);
  const md = fs.existsSync(abs) ? fs.readFileSync(abs, "utf8") : "";
  const tag = docRel;
  const missingCh = CHAPTERS.filter((c) => {
    const re = new RegExp(`^##\\s*${c.no}\\s*[).、.]\\s*${c.title}`, "m");
    return !re.test(md);
  });
  check(
    G_DOC,
    `${tag} 含 7 个固定章节标题`,
    missingCh.length === 0,
    missingCh.length ? `缺少: ${missingCh.map((c) => `${c.no}) ${c.title}`).join("; ")}` : ""
  );
  const refs = extractPaths(md);
  check(G_DOC, `${tag} 引用真实仓库路径 ≥10 条`, refs.length >= 10, `实际 ${refs.length}`);
  const bad = refs.filter((p) => !relExists(p));
  check(G_DOC, `${tag} 引用路径全部存在`, bad.length === 0, bad.slice(0, 8).join(", "));
  const deleted = DELETED_REFS.filter((x) => md.includes(x));
  check(G_DOC, `${tag} 无已删除 work-mode 路径引用`, deleted.length === 0, deleted.join(", "));
}

// 每篇领域文档关键文件路径与数据 keyFiles 一致（至少在文档中出现）
for (const reg of REGISTRY) {
  const abs = path.resolve(ARCH, "domains", `${reg.slug}.md`);
  const md = fs.existsSync(abs) ? fs.readFileSync(abs, "utf8") : "";
  const d = DOMAINS.find((x) => x && x.id === reg.id);
  if (!d || !Array.isArray(d.keyFiles)) continue;
  const miss = d.keyFiles.filter((k) => k && typeof k.path === "string" && !md.includes(k.path));
  check(G_DOC, `${reg.id} 文档包含数据中全部 keyFiles 路径`, miss.length === 0, miss.map((k) => k.path).join(", "));
}

// D11：F01–F08 流程表与数据一致
const d11Abs = path.resolve(ARCH, "domains", `${FLOW_DOC}.md`);
const d11Md = fs.existsSync(d11Abs) ? fs.readFileSync(d11Abs, "utf8") : "";
for (const f of FLOWS) {
  const id = f && f.id ? f.id : "(unknown)";
  const steps = f && Array.isArray(f.steps) ? f.steps : [];
  const heading = new RegExp(`###\\s*${id}\\s+([^（(\\n]+?)\\s*[（(]\\s*(\\d+)\\s*步\\s*[）)]`);
  const hm = d11Md.match(heading);
  check(
    G_D11,
    `${id} 标题存在且名称/步数与数据一致`,
    !!hm && hm[1].trim() === f.name && Number(hm[2]) === steps.length,
    hm ? `文档 "${hm[1].trim()}（${hm[2]} 步）" vs 数据 "${f.name}（${steps.length} 步）"` : "未找到标题"
  );
  const start = d11Md.indexOf(`### ${id}`);
  const nextIdx = start >= 0 ? d11Md.indexOf("\n### F", start + 5) : -1;
  const sec = start >= 0 ? d11Md.slice(start, nextIdx < 0 ? undefined : nextIdx) : "";
  const missLabels = steps.filter((s) => s && isStr(s.label) && !sec.includes(s.label));
  check(G_D11, `${id} 每个步骤 label 在文档流程表出现`, missLabels.length === 0, missLabels.map((s) => s.label).join(" | "));
  const missFromTo = steps.filter((s) => s && !sec.includes(`${s.from} → ${s.to}`));
  check(G_D11, `${id} 每个步骤 from → to 在文档流程表出现`, missFromTo.length === 0, missFromTo.map((s) => `${s.from}→${s.to}`).join(", "));
}

// ========== 汇总 ==========
console.log("\n================ 校验汇总 ================");
const byGroup = new Map();
for (const r of results) {
  const g = byGroup.get(r.group) || { pass: 0, fail: 0 };
  if (r.ok) g.pass++;
  else g.fail++;
  byGroup.set(r.group, g);
}
for (const [g, v] of byGroup) {
  console.log(`${g}: PASS ${v.pass} / FAIL ${v.fail}`);
}
console.log(`总计: ${results.length} 项断言，通过 ${passed}，失败 ${failed}`);
console.log(failed === 0 ? "RESULT: PASS" : "RESULT: FAIL");
process.exit(failed === 0 ? 0 : 1);
