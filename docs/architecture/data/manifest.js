// 1t-code 架构图元数据（静态生成，无运行时计算）
window.ARCH_META = {
  schemaVersion: 1,
  generatedAt: "2026-12-29",
  title: "1t-code 架构图",
  subtitle: "1t-code 桌面应用分层架构与跨层关键流程（10 个领域 · 8 条流程）",
  layers: ["presentation", "logic", "runtime", "native", "infra"],
  domains: [
    {"id":"D01","slug":"D01-shell-ui","name":"外壳与工作台 UI","layer":"presentation","files":77,"doc":"domains/D01-shell-ui.md","data":"data/D01-shell-ui.js"},
    {"id":"D02","slug":"D02-chat-models","name":"对话与模型","layer":"presentation","files":296,"doc":"domains/D02-chat-models.md","data":"data/D02-chat-models.js"},
    {"id":"D03","slug":"D03-kernel-collab","name":"内核与协作","layer":"logic","files":203,"doc":"domains/D03-kernel-collab.md","data":"data/D03-kernel-collab.js"},
    {"id":"D04","slug":"D04-ide-editor","name":"IDE 与编辑器","layer":"logic","files":499,"doc":"domains/D04-ide-editor.md","data":"data/D04-ide-editor.js"},
    {"id":"D05","slug":"D05-terminal-native","name":"终端与原生","layer":"native","files":106,"doc":"domains/D05-terminal-native.md","data":"data/D05-terminal-native.js"},
    {"id":"D06","slug":"D06-remote-network","name":"远程与网络","layer":"runtime","files":163,"doc":"domains/D06-remote-network.md","data":"data/D06-remote-network.js"},
    {"id":"D07","slug":"D07-browser-debug","name":"浏览器与调试","layer":"logic","files":88,"doc":"domains/D07-browser-debug.md","data":"data/D07-browser-debug.js"},
    {"id":"D08","slug":"D08-platform-data","name":"平台与数据","layer":"infra","files":123,"doc":"domains/D08-platform-data.md","data":"data/D08-platform-data.js"},
    {"id":"D09","slug":"D09-engine-host","name":"引擎与内核宿主","layer":"runtime","files":280,"doc":"domains/D09-engine-host.md","data":"data/D09-engine-host.js"},
    {"id":"D10","slug":"D10-build-release","name":"构建与发布","layer":"infra","files":1694,"doc":"domains/D10-build-release.md","data":"data/D10-build-release.js"},
  ],
  flows: [
    {"id":"F01","name":"应用启动与数据目录解析","stepCount":11},
    {"id":"F02","name":"Agent 对话回合与工具调用","stepCount":9},
    {"id":"F03","name":"编排器 Plan+QA 门禁与 Board","stepCount":9},
    {"id":"F04","name":"SSH 远程主机项目","stepCount":8},
    {"id":"F05","name":"手机配对与 Link/iroh","stepCount":8},
    {"id":"F06","name":"自动更新与发布","stepCount":7},
    {"id":"F07","name":"浏览器扩展桥与网页自动化","stepCount":7},
    {"id":"F08","name":"内核插件安装与 Bun 宿主","stepCount":8},
  ],
  totals: { domains: 10, flows: 8, files: 3529 }
};
