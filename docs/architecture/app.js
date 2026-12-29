/* 1t-code 架构图 — 离线交互应用（纯 DOM API + textContent / createElementNS，无网络请求） */
(function () {
  'use strict';

  var SVG_NS = 'http://www.w3.org/2000/svg';

  var LAYERS = ['presentation', 'logic', 'runtime', 'native', 'infra'];
  var LAYER_META = {
    presentation: { zh: '表现层', en: 'presentation', color: '#4f9cff' },
    logic: { zh: '逻辑层', en: 'logic', color: '#a678ff' },
    runtime: { zh: '运行时层', en: 'runtime', color: '#2dd4bf' },
    native: { zh: '原生层', en: 'native', color: '#fbbf24' },
    infra: { zh: '基础设施层', en: 'infra', color: '#f472b6' }
  };

  /* 画布几何常量（与视口无关） */
  var CW = 240;
  var CH = 112;
  var GX = 20;
  var PAD = 24;
  var LABEL_H = 34;
  var ROW_H = LABEL_H + CH + PAD;
  var MARGIN_X = 40;
  var MARGIN_TOP = 16;
  var MARGIN_BOTTOM = 24;

  var MIN_SCALE = 0.5;
  var MAX_SCALE = 2.0;
  var ZOOM_STEP = 0.1;
  var PLAY_MS = 1200;

  var state = {
    domains: [],
    flows: [],
    meta: null,
    byId: {},
    depMap: {},
    layout: {},
    canvasW: 840,
    canvasH: 890,
    edges: [],
    edgeCount: 0,
    cardEls: {},
    view: 'arch',
    selectedId: null,
    query: '',
    scale: 1,
    panX: 0,
    panY: 0,
    fitScale: 1,
    manualPan: false,
    currentFlowId: null,
    currentStep: 0,
    playing: false,
    playTimer: null
  };

  var dom = {};
  var drag = null;
  var initialized = false;

  /* ---------- 工具函数 ---------- */
  function has(obj, key) {
    return Object.prototype.hasOwnProperty.call(obj, key);
  }

  function asArray(v) {
    return Array.isArray(v) ? v : [];
  }

  function asText(v, fallback) {
    if (typeof v === 'string') return v;
    if (typeof v === 'number' && isFinite(v)) return String(v);
    if (v == null) return fallback == null ? '' : fallback;
    return fallback == null ? '' : fallback;
  }

  function clamp(v, lo, hi) {
    return v < lo ? lo : (v > hi ? hi : v);
  }

  function round1(v) {
    return Math.round(v * 10) / 10;
  }

  function el(tag, cls, text) {
    var n = document.createElement(tag);
    if (cls) n.className = cls;
    if (text != null) n.textContent = String(text);
    return n;
  }

  function svgEl(tag, attrs) {
    var n = document.createElementNS(SVG_NS, tag);
    if (attrs) {
      for (var k in attrs) {
        if (has(attrs, k)) n.setAttribute(k, String(attrs[k]));
      }
    }
    return n;
  }

  function layerColor(layer) {
    return (LAYER_META[layer] && LAYER_META[layer].color) || '#4f9cff';
  }

  function layerZh(layer) {
    return (LAYER_META[layer] && LAYER_META[layer].zh) || layer;
  }

  function normalLayer(layer) {
    return LAYERS.indexOf(layer) >= 0 ? layer : 'logic';
  }

  /* ---------- 数据加载与归一化 ---------- */
  function loadData() {
    var rawDomains = asArray(window.ARCH_DOMAINS);
    var rawFlows = asArray(window.ARCH_FLOWS);
    var rawMeta = (window.ARCH_META && typeof window.ARCH_META === 'object') ? window.ARCH_META : null;

    var domains = [];
    var byId = {};
    rawDomains.forEach(function (raw) {
      if (!raw || typeof raw !== 'object') return;
      var id = asText(raw.id, '');
      if (!id || byId[id]) return;
      var d = {
        id: id,
        slug: asText(raw.slug, id),
        name: asText(raw.name, id),
        layer: normalLayer(asText(raw.layer, 'logic')),
        summary: asText(raw.summary, ''),
        paths: asArray(raw.paths).map(function (p) { return asText(p, ''); }).filter(Boolean),
        responsibilities: asArray(raw.responsibilities).map(function (p) { return asText(p, ''); }).filter(Boolean),
        keyFiles: asArray(raw.keyFiles).map(function (k) {
          if (!k || typeof k !== 'object') return null;
          var path = asText(k.path, '');
          if (!path) return null;
          return { path: path, role: asText(k.role, '') };
        }).filter(Boolean),
        dependencies: [],
        components: asArray(raw.components).map(function (c) {
          if (!c || typeof c !== 'object') return null;
          var name = asText(c.name, '');
          if (!name) return null;
          return { name: name, desc: asText(c.desc, '') };
        }).filter(Boolean),
        stats: {
          files: (raw.stats && typeof raw.stats === 'object' && typeof raw.stats.files === 'number') ? raw.stats.files : 0,
          lines: (raw.stats && typeof raw.stats === 'object' && typeof raw.stats.lines === 'number') ? raw.stats.lines : null
        }
      };
      var seenDep = {};
      asArray(raw.dependencies).forEach(function (dep) {
        var depId = asText(dep, '');
        if (!depId || depId === id || seenDep[depId]) return;
        seenDep[depId] = true;
        d.dependencies.push(depId);
      });
      domains.push(d);
      byId[id] = d;
    });

    var flows = [];
    var seenFlow = {};
    rawFlows.forEach(function (raw) {
      if (!raw || typeof raw !== 'object') return;
      var id = asText(raw.id, '');
      if (!id || seenFlow[id]) return;
      seenFlow[id] = true;
      var steps = asArray(raw.steps).map(function (s) {
        if (!s || typeof s !== 'object') return null;
        var from = asText(s.from, '');
        var to = asText(s.to, '');
        if (!from && !to) return null;
        return {
          from: from,
          to: to,
          fromLabel: asText(s.fromLabel, ''),
          toLabel: asText(s.toLabel, ''),
          label: asText(s.label, '')
        };
      }).filter(Boolean);
      flows.push({
        id: id,
        name: asText(raw.name, id),
        desc: asText(raw.desc, ''),
        steps: steps
      });
    });

    var totalFiles = 0;
    domains.forEach(function (d) { totalFiles += (d.stats.files || 0); });

    var meta = null;
    if (rawMeta) {
      meta = {
        schemaVersion: typeof rawMeta.schemaVersion === 'number' ? rawMeta.schemaVersion : 1,
        generatedAt: asText(rawMeta.generatedAt, ''),
        title: asText(rawMeta.title, '1t-code 架构图'),
        subtitle: asText(rawMeta.subtitle, '分层架构与跨层关键流程（离线交互视图）'),
        layers: asArray(rawMeta.layers).filter(function (l) { return LAYERS.indexOf(l) >= 0; }),
        totals: (rawMeta.totals && typeof rawMeta.totals === 'object') ? rawMeta.totals : {}
      };
      if (meta.layers.length === 0) meta.layers = LAYERS.slice();
    } else {
      meta = {
        schemaVersion: 1,
        generatedAt: '',
        title: '1t-code 架构图',
        subtitle: '分层架构与跨层关键流程（离线交互视图）',
        layers: LAYERS.slice(),
        totals: {}
      };
    }
    meta.totals = {
      domains: domains.length,
      flows: flows.length,
      files: totalFiles
    };

    state.domains = domains;
    state.flows = flows;
    state.meta = meta;
    state.byId = byId;
    state.depMap = {};
    domains.forEach(function (d) {
      var set = {};
      d.dependencies.forEach(function (dep) { set[dep] = true; });
      state.depMap[d.id] = set;
    });
  }

  /* ---------- 布局计算 ---------- */
  function buildLayout() {
    if (state.domains.length === 0) {
      state.layout = {};
      state.canvasW = 720;
      state.canvasH = 420;
      return;
    }
    var rows = [];
    LAYERS.forEach(function () { rows.push([]); });
    state.domains.forEach(function (d) {
      var li = LAYERS.indexOf(d.layer);
      if (li < 0) li = 1;
      rows[li].push(d);
    });
    var maxN = 1;
    rows.forEach(function (r) { if (r.length > maxN) maxN = r.length; });
    var maxRowW = maxN * CW + (maxN - 1) * GX;
    state.canvasW = maxRowW + MARGIN_X * 2;
    state.canvasH = MARGIN_TOP + LAYERS.length * ROW_H + MARGIN_BOTTOM;

    state.layout = {};
    rows.forEach(function (row, li) {
      var w = row.length * CW + Math.max(0, row.length - 1) * GX;
      var x0 = (state.canvasW - w) / 2;
      var y = MARGIN_TOP + li * ROW_H + LABEL_H;
      row.forEach(function (d, i) {
        state.layout[d.id] = {
          x: x0 + i * (CW + GX),
          y: y,
          row: li,
          layer: LAYERS[li]
        };
      });
    });
  }

  /* ---------- 渲染：页眉 ---------- */
  function renderHeader() {
    var meta = state.meta;
    if (dom.titleEl) dom.titleEl.textContent = meta.title;
    if (dom.subtitleEl) dom.subtitleEl.textContent = meta.subtitle;
    document.title = meta.title;

    dom.statsEl.textContent = '';
    var pills = [
      ['领域', state.domains.length],
      ['流程', state.flows.length],
      ['文件', meta.totals.files || 0],
      ['依赖连线', state.edgeCount]
    ];
    pills.forEach(function (p) {
      var span = el('span', 'stat-pill');
      span.appendChild(el('strong', null, p[1]));
      span.appendChild(document.createTextNode(' ' + p[0]));
      dom.statsEl.appendChild(span);
    });
  }

  /* ---------- 渲染：分层画布 ---------- */
  function renderCanvas() {
    dom.layersEl.textContent = '';

    dom.layersEl.style.width = state.canvasW + 'px';
    dom.layersEl.style.height = state.canvasH + 'px';

    /* 层带与层标题 */
    var bandLeft = MARGIN_X;
    var bandWidth = Math.max(120, state.canvasW - MARGIN_X * 2);
    LAYERS.forEach(function (layer, li) {
      var meta = LAYER_META[layer] || { zh: layer, en: layer, color: '#4f9cff' };
      var band = el('div', 'layer-band layer-' + layer);
      band.style.left = bandLeft + 'px';
      band.style.top = (MARGIN_TOP + li * ROW_H) + 'px';
      band.style.width = bandWidth + 'px';
      band.style.height = (LABEL_H + CH + 10) + 'px';
      band.setAttribute('aria-hidden', 'true');

      var label = el('div', 'layer-label layer-' + layer);
      label.appendChild(el('span', 'layer-dot'));
      label.appendChild(el('span', null, meta.zh));
      label.appendChild(el('span', 'layer-en', meta.en));
      band.appendChild(label);
      dom.layersEl.appendChild(band);
    });

    /* 空状态 */
    if (state.domains.length === 0) {
      var empty = el('div', 'empty-state');
      empty.appendChild(el('strong', null, '架构数据尚未就绪'));
      empty.appendChild(document.createTextNode('未检测到 window.ARCH_DOMAINS。请确认 data/ 目录下的领域数据脚本已生成并与 index.html 同目录加载。'));
      dom.layersEl.appendChild(empty);
      dom.cardEls = {};
      return;
    }

    /* 卡片 */
    state.cardEls = {};
    state.domains.forEach(function (d) {
      var pos = state.layout[d.id];
      if (!pos) return;
      var card = el('div', 'card layer-' + d.layer);
      card.setAttribute('role', 'button');
      card.setAttribute('tabindex', '0');
      card.setAttribute('data-id', d.id);
      card.setAttribute('aria-label', d.id + ' ' + d.name + '，' + layerZh(d.layer) + '，' + (d.stats.files || 0) + ' 个文件');
      card.style.left = pos.x + 'px';
      card.style.top = pos.y + 'px';

      var head = el('div', 'card-head');
      head.appendChild(el('span', 'card-id', d.id));
      head.appendChild(el('span', 'card-layer', d.layer));
      card.appendChild(head);

      card.appendChild(el('div', 'card-name', d.name));
      card.appendChild(el('div', 'card-summary', d.summary));
      card.appendChild(el('div', 'card-meta', (d.stats.files || 0) + ' 文件'));

      (function (id) {
        card.addEventListener('click', function (e) {
          e.stopPropagation();
          openDomain(id);
        });
        card.addEventListener('keydown', function (e) {
          if (e.key === 'Enter' || e.key === ' ' || e.key === 'Spacebar') {
            e.preventDefault();
            e.stopPropagation();
            openDomain(id);
          }
        });
      })(d.id);

      dom.layersEl.appendChild(card);
      state.cardEls[d.id] = card;
    });
  }

  /* ---------- 渲染：SVG 边 ---------- */
  function edgeGeometry(a, b, mutual, from, to, counter) {
    var sx, sy, tx, ty, c1x, c1y, c2x, c2y;
    if (a.row === b.row) {
      var row = a.row;
      var count = counter[row] || 0;
      var ltr = a.x <= b.x;
      sx = ltr ? a.x + CW : a.x;
      sy = a.y + CH / 2;
      tx = ltr ? b.x : b.x + CW;
      ty = b.y + CH / 2;
      var side;
      var offset;
      if (mutual) {
        /* 双向同层：两条边分别向上/向下错开弧线 */
        side = ltr ? -1 : 1;
        offset = 50 + 12;
      } else {
        side = (count % 2 === 0) ? -1 : 1;
        offset = 50 + 12 * Math.floor(count / 2);
      }
      counter[row] = count + 1;
      var half = (tx - sx) / 2;
      c1x = sx + half;
      c1y = sy + side * offset;
      c2x = tx - half;
      c2y = ty + side * offset;
    } else {
      var below = b.row > a.row;
      /* 跨层双向依赖：两条边平行错开 12px */
      var shift = mutual ? ((from < to) ? 12 : -12) : 0;
      sx = a.x + CW / 2 + shift;
      sy = below ? a.y + CH : a.y;
      tx = b.x + CW / 2 + shift;
      ty = below ? b.y : b.y + CH;
      var my = (ty - sy) * 0.5;
      c1x = sx;
      c1y = sy + my;
      c2x = tx;
      c2y = ty - my;
    }
    return 'M ' + round1(sx) + ' ' + round1(sy) +
      ' C ' + round1(c1x) + ' ' + round1(c1y) +
      ', ' + round1(c2x) + ' ' + round1(c2y) +
      ', ' + round1(tx) + ' ' + round1(ty);
  }

  function renderEdges() {
    dom.svgEl.textContent = '';
    dom.svgEl.setAttribute('width', String(state.canvasW));
    dom.svgEl.setAttribute('height', String(state.canvasH));
    dom.svgEl.setAttribute('viewBox', '0 0 ' + state.canvasW + ' ' + state.canvasH);
    state.edges = [];

    if (state.domains.length === 0) return;

    var defs = svgEl('defs');
    LAYERS.forEach(function (layer) {
      var marker = svgEl('marker', {
        id: 'arrow-' + layer,
        viewBox: '0 0 10 10',
        refX: '9',
        refY: '5',
        markerWidth: '7',
        markerHeight: '7',
        orient: 'auto',
        markerUnits: 'strokeWidth'
      });
      var arrow = svgEl('path', {
        d: 'M0,0 L10,5 L0,10 z',
        fill: layerColor(layer)
      });
      marker.appendChild(arrow);
      defs.appendChild(marker);
    });
    dom.svgEl.appendChild(defs);

    var sameRowCounter = {};
    state.domains.forEach(function (d) {
      var a = state.layout[d.id];
      if (!a) return;
      var seen = {};
      d.dependencies.forEach(function (toId) {
        if (toId === d.id || seen[toId]) return;
        seen[toId] = true;
        var b = state.layout[toId];
        if (!b) return;
        var mutual = !!(state.depMap[toId] && state.depMap[toId][d.id]);
        var dAttr = edgeGeometry(a, b, mutual, d.id, toId, sameRowCounter);
        var path = svgEl('path', {
          d: dAttr,
          'class': 'edge',
          stroke: layerColor(a.layer),
          'stroke-width': '1.6',
          fill: 'none',
          'marker-end': 'url(#arrow-' + a.layer + ')',
          'data-from': d.id,
          'data-to': toId
        });
        dom.svgEl.appendChild(path);
        state.edges.push({ from: d.id, to: toId, el: path });
      });
    });
    state.edgeCount = state.edges.length;
  }

  /* ---------- 详情面板 ---------- */
  function renderDetail(domain) {
    var body = dom.detailBody;
    body.textContent = '';
    var layers = LAYERS.map(function (l) { return 'layer-' + l; });
    dom.detailEl.classList.remove.apply(dom.detailEl.classList, layers);

    if (!domain) {
      var p = el('p', 'detail-empty', '点击架构图中的领域卡片查看详情，或使用搜索定位领域与流程。');
      body.appendChild(p);
      return;
    }

    dom.detailEl.classList.add('layer-' + domain.layer);

    /* 标题区 */
    var header = el('div', 'detail-header');
    var idRow = el('div', 'detail-id-row');
    idRow.appendChild(el('span', 'detail-id', domain.id));
    var badge = el('span', 'detail-layer layer-' + domain.layer, layerZh(domain.layer) + ' · ' + domain.layer);
    idRow.appendChild(badge);
    header.appendChild(idRow);
    header.appendChild(el('h2', 'detail-name', domain.name));
    body.appendChild(header);

    body.appendChild(el('p', 'detail-summary', domain.summary || '（暂无摘要）'));

    /* 职责 */
    if (domain.responsibilities.length) {
      var secR = el('section', 'detail-section');
      secR.appendChild(el('h3', null, '职责'));
      var ul = el('ul');
      domain.responsibilities.forEach(function (item) {
        ul.appendChild(el('li', null, item));
      });
      secR.appendChild(ul);
      body.appendChild(secR);
    }

    /* 组件 */
    if (domain.components.length) {
      var secC = el('section', 'detail-section');
      secC.appendChild(el('h3', null, '核心组件'));
      var list = el('div', 'comp-list');
      domain.components.forEach(function (c) {
        var item = el('div', 'comp-item');
        item.appendChild(el('div', 'comp-name', c.name));
        if (c.desc) item.appendChild(el('div', 'comp-desc', c.desc));
        list.appendChild(item);
      });
      secC.appendChild(list);
      body.appendChild(secC);
    }

    /* 关键文件 */
    if (domain.keyFiles.length) {
      var secK = el('section', 'detail-section');
      secK.appendChild(el('h3', null, '关键文件'));
      var table = el('table', 'keyfile-table');
      var thead = document.createElement('thead');
      var trh = document.createElement('tr');
      trh.appendChild(el('th', null, '路径'));
      trh.appendChild(el('th', null, '作用'));
      thead.appendChild(trh);
      table.appendChild(thead);
      var tbody = document.createElement('tbody');
      domain.keyFiles.forEach(function (kf) {
        var tr = document.createElement('tr');
        var tdPath = document.createElement('td');
        tdPath.appendChild(el('span', 'keyfile-path', kf.path));
        tr.appendChild(tdPath);
        var tdRole = document.createElement('td');
        tdRole.textContent = kf.role || '—';
        tr.appendChild(tdRole);
        tbody.appendChild(tr);
      });
      table.appendChild(tbody);
      secK.appendChild(table);
      body.appendChild(secK);
    }

    /* 依赖 */
    var secD = el('section', 'detail-section');
    secD.appendChild(el('h3', null, '依赖（出边）'));
    secD.appendChild(buildChipRow(domain.dependencies, '无下游依赖'));
    body.appendChild(secD);

    var incoming = [];
    state.domains.forEach(function (other) {
      if (other.dependencies.indexOf(domain.id) >= 0) incoming.push(other.id);
    });
    var secI = el('section', 'detail-section');
    secI.appendChild(el('h3', null, '被依赖（入边）'));
    secI.appendChild(buildChipRow(incoming, '无上游依赖'));
    body.appendChild(secI);

    /* 统计 */
    var secS = el('section', 'detail-section');
    secS.appendChild(el('h3', null, '统计'));
    var grid = el('div', 'stat-grid');
    var box1 = el('div', 'stat-box');
    box1.appendChild(el('div', 'stat-num', String(domain.stats.files || 0)));
    box1.appendChild(el('div', 'stat-key', '文件数（stats.files）'));
    grid.appendChild(box1);
    var box2 = el('div', 'stat-box');
    box2.appendChild(el('div', 'stat-num', domain.stats.lines == null ? '—' : String(domain.stats.lines)));
    box2.appendChild(el('div', 'stat-key', '代码行数（stats.lines）'));
    grid.appendChild(box2);
    secS.appendChild(grid);
    body.appendChild(secS);

    /* 文档链接 */
    var secL = el('section', 'detail-section');
    secL.appendChild(el('h3', null, '领域文档'));
    var link = el('a', 'doc-link');
    link.setAttribute('href', 'domains/' + domain.slug + '.md');
    link.setAttribute('target', '_blank');
    link.setAttribute('rel', 'noopener');
    link.textContent = '查看领域文档 domains/' + domain.slug + '.md';
    secL.appendChild(link);
    body.appendChild(secL);

    body.scrollTop = 0;
  }

  function buildChipRow(ids, emptyText) {
    var row = el('div', 'chip-row');
    if (!ids || ids.length === 0) {
      row.appendChild(el('span', 'chip-empty', emptyText || '无'));
      return row;
    }
    ids.forEach(function (id) {
      var target = state.byId[id];
      var chip = el('button', 'chip');
      chip.type = 'button';
      chip.appendChild(el('span', 'chip-id', id));
      chip.appendChild(el('span', null, target ? target.name : '（数据缺失）'));
      if (target) {
        chip.setAttribute('aria-label', '查看依赖领域 ' + id + ' ' + target.name);
        chip.addEventListener('click', function () { openDomain(id); });
      } else {
        chip.disabled = true;
      }
      row.appendChild(chip);
    });
    return row;
  }

  function openDomain(id) {
    if (!state.byId[id]) return;
    if (state.view !== 'arch') switchView('arch');
    state.selectedId = id;
    renderDetail(state.byId[id]);
    dom.detailEl.classList.add('open');
    updateHighlights();
  }

  function closeDetail() {
    state.selectedId = null;
    dom.detailEl.classList.remove('open');
    renderDetail(null);
    updateHighlights();
  }

  /* ---------- 流程视图 ---------- */
  function renderFlowList() {
    dom.flowListEl.textContent = '';
    if (state.flows.length === 0) {
      dom.flowListEl.appendChild(el('p', 'chip-empty', '暂无流程数据（window.ARCH_FLOWS 为空）。'));
      return;
    }
    state.flows.forEach(function (flow) {
      var btn = el('button', 'flow-item');
      btn.type = 'button';
      btn.setAttribute('data-flow-id', flow.id);
      btn.setAttribute('aria-label', '流程 ' + flow.id + ' ' + flow.name);
      btn.appendChild(el('span', 'flow-id', flow.id));
      btn.appendChild(el('span', 'flow-name', flow.name));
      btn.appendChild(el('span', 'flow-count', flow.steps.length + ' 步'));
      btn.addEventListener('click', function () { selectFlow(flow.id); });
      dom.flowListEl.appendChild(btn);
    });
  }

  function currentFlow() {
    if (!state.currentFlowId) return null;
    for (var i = 0; i < state.flows.length; i++) {
      if (state.flows[i].id === state.currentFlowId) return state.flows[i];
    }
    return null;
  }

  function selectFlow(id) {
    var found = null;
    for (var i = 0; i < state.flows.length; i++) {
      if (state.flows[i].id === id) { found = state.flows[i]; break; }
    }
    if (!found) return;
    stopPlay();
    state.currentFlowId = id;
    state.currentStep = 0;
    renderFlowSteps(found);
    updateFlowListState();
    updateHighlights();
  }

  function renderFlowSteps(flow) {
    dom.flowStepsEl.textContent = '';
    dom.flowTitleEl.textContent = flow.id + ' ' + flow.name;
    dom.flowDescEl.textContent = flow.desc || '';
    if (flow.steps.length === 0) {
      dom.flowStepsEl.appendChild(el('li', 'chip-empty', '该流程暂无步骤数据。'));
      return;
    }
    flow.steps.forEach(function (step, i) {
      var li = el('li', 'step-item');
      li.setAttribute('tabindex', '0');
      li.setAttribute('role', 'button');
      li.setAttribute('aria-label', '步骤 ' + (i + 1) + '：' + step.from + ' 到 ' + step.to + '，' + step.label);

      var top = el('div', 'step-top');
      top.appendChild(el('span', 'step-num', String(i + 1)));

      var route = el('span', 'step-route');
      route.appendChild(buildStepNode(step.from, step.fromLabel));
      route.appendChild(el('span', 'step-arrow', '→'));
      route.appendChild(buildStepNode(step.to, step.toLabel));
      top.appendChild(route);
      li.appendChild(top);

      li.appendChild(el('div', 'step-label', step.label || '（无描述）'));

      (function (idx) {
        li.addEventListener('click', function () { setStep(idx); });
        li.addEventListener('keydown', function (e) {
          if (e.key === 'Enter' || e.key === ' ' || e.key === 'Spacebar') {
            e.preventDefault();
            setStep(idx);
          }
        });
      })(i);

      dom.flowStepsEl.appendChild(li);
    });
    updateStepUI();
  }

  function buildStepNode(code, label) {
    var node = el('span', 'step-node');
    if (code) node.appendChild(el('b', null, code));
    if (label) node.appendChild(document.createTextNode((code ? ' ' : '') + label));
    if (!code && !label) node.appendChild(document.createTextNode('—'));
    return node;
  }

  function updateStepUI() {
    var flow = currentFlow();
    if (!flow) return;
    var items = dom.flowStepsEl.children;
    for (var i = 0; i < items.length; i++) {
      var li = items[i];
      if (!li.classList || !li.classList.contains('step-item')) continue;
      li.classList.toggle('active', i === state.currentStep);
      li.classList.toggle('done', i < state.currentStep);
      if (i === state.currentStep) {
        try { li.scrollIntoView({ block: 'nearest' }); } catch (err) { /* noop */ }
      }
    }
    var disabledPrev = state.currentStep <= 0;
    var disabledNext = state.currentStep >= flow.steps.length - 1;
    if (dom.flowPrevEl) dom.flowPrevEl.disabled = disabledPrev;
    if (dom.flowNextEl) dom.flowNextEl.disabled = disabledNext;
  }

  function setStep(i) {
    var flow = currentFlow();
    if (!flow || flow.steps.length === 0) return;
    state.currentStep = clamp(i, 0, flow.steps.length - 1);
    updateStepUI();
    updateHighlights();
  }

  function nextStep() {
    var flow = currentFlow();
    if (!flow || flow.steps.length === 0) return;
    if (state.currentStep >= flow.steps.length - 1) {
      stopPlay();
      return;
    }
    setStep(state.currentStep + 1);
  }

  function prevStep() {
    var flow = currentFlow();
    if (!flow || flow.steps.length === 0) return;
    setStep(state.currentStep - 1);
  }

  function startPlay() {
    var flow = currentFlow();
    if (!flow || flow.steps.length === 0) return;
    if (state.currentStep >= flow.steps.length - 1) setStep(0);
    state.playing = true;
    dom.flowPlayEl.textContent = '⏸ 暂停';
    dom.flowPlayEl.setAttribute('aria-pressed', 'true');
    dom.flowPlayEl.setAttribute('aria-label', '暂停自动播放');
    if (state.playTimer) clearInterval(state.playTimer);
    state.playTimer = setInterval(function () {
      var f = currentFlow();
      if (!f || f.steps.length === 0) { stopPlay(); return; }
      if (state.currentStep >= f.steps.length - 1) { stopPlay(); return; }
      setStep(state.currentStep + 1);
    }, PLAY_MS);
  }

  function stopPlay() {
    if (state.playTimer) {
      clearInterval(state.playTimer);
      state.playTimer = null;
    }
    state.playing = false;
    if (dom.flowPlayEl) {
      dom.flowPlayEl.textContent = '▶ 播放';
      dom.flowPlayEl.setAttribute('aria-pressed', 'false');
      dom.flowPlayEl.setAttribute('aria-label', '自动播放');
    }
  }

  function togglePlay() {
    if (state.playing) stopPlay();
    else startPlay();
  }

  function updateFlowListState() {
    var q = state.query.trim().toLowerCase();
    var children = dom.flowListEl.children;
    for (var i = 0; i < children.length; i++) {
      var btn = children[i];
      if (!btn.classList || !btn.classList.contains('flow-item')) continue;
      var id = btn.getAttribute('data-flow-id');
      btn.classList.toggle('active', id === state.currentFlowId);
      if (id === state.currentFlowId) btn.setAttribute('aria-current', 'true');
      else btn.removeAttribute('aria-current');
      if (q) {
        var flow = null;
        for (var k = 0; k < state.flows.length; k++) {
          if (state.flows[k].id === id) { flow = state.flows[k]; break; }
        }
        var ok = flow ? flowMatches(flow, q) : false;
        btn.classList.toggle('match', ok);
        btn.classList.toggle('dim', !ok);
      } else {
        btn.classList.remove('match', 'dim');
      }
    }
  }

  /* ---------- 视图切换 ---------- */
  function switchView(view) {
    if (view !== 'arch' && view !== 'flow') return;
    if (state.view === view) return;
    if (view === 'arch') stopPlay();
    state.view = view;
    dom.contentEl.classList.toggle('view-flow', view === 'flow');
    dom.contentEl.classList.toggle('view-arch', view === 'arch');

    var tabs = dom.viewTabsEl.querySelectorAll('.tab-btn');
    for (var i = 0; i < tabs.length; i++) {
      var active = tabs[i].getAttribute('data-view') === view;
      tabs[i].classList.toggle('active', active);
      tabs[i].setAttribute('aria-selected', active ? 'true' : 'false');
    }

    dom.flowListPaneEl.hidden = view !== 'flow';
    dom.flowPaneEl.hidden = view !== 'flow';

    if (view === 'flow') {
      if (state.flows.length > 0) {
        var keep = currentFlow() ? state.currentFlowId : state.flows[0].id;
        if (!currentFlow()) {
          selectFlow(keep);
        } else {
          updateFlowListState();
        }
      }
    }
    updateHighlights();
    handleResize();
  }

  /* ---------- 搜索与高亮 ---------- */
  function domainMatches(d, q) {
    var fields = [d.id, d.name, d.summary, d.slug, d.layer];
    d.responsibilities.forEach(function (s) { fields.push(s); });
    d.paths.forEach(function (s) { fields.push(s); });
    d.components.forEach(function (c) { fields.push(c.name, c.desc); });
    d.keyFiles.forEach(function (k) { fields.push(k.path, k.role); });
    for (var i = 0; i < fields.length; i++) {
      if (String(fields[i] || '').toLowerCase().indexOf(q) !== -1) return true;
    }
    return false;
  }

  function flowMatches(flow, q) {
    var fields = [flow.id, flow.name, flow.desc];
    flow.steps.forEach(function (s) {
      fields.push(s.from, s.to, s.fromLabel, s.toLabel, s.label);
    });
    for (var i = 0; i < fields.length; i++) {
      if (String(fields[i] || '').toLowerCase().indexOf(q) !== -1) return true;
    }
    return false;
  }

  function computeMatched(q) {
    var matched = {};
    state.domains.forEach(function (d) {
      if (domainMatches(d, q)) matched[d.id] = true;
    });
    return matched;
  }

  function setCardClass(id, name, on) {
    var card = state.cardEls[id];
    if (card) card.classList.toggle(name, !!on);
  }

  function updateHighlights() {
    var q = state.query.trim().toLowerCase();
    var matched = q ? computeMatched(q) : null;

    if (state.view === 'flow') {
      updateFlowListState();
    }

    /* 流程视图：按当前步骤高亮 */
    if (state.view === 'flow') {
      var flow = currentFlow();
      var step = (flow && flow.steps.length) ? flow.steps[state.currentStep] : null;
      state.domains.forEach(function (d) {
        var card = state.cardEls[d.id];
        if (!card) return;
        card.classList.remove('match', 'selected');
        if (step) {
          var involved = d.id === step.from || d.id === step.to;
          card.classList.toggle('flow-active', involved);
          card.classList.toggle('dim', !involved);
        } else {
          card.classList.remove('flow-active', 'dim');
        }
      });
      state.edges.forEach(function (e) {
        var hl = !!step && e.from === step.from && e.to === step.to;
        e.el.classList.toggle('hl', hl);
        e.el.classList.toggle('dim', !!step && !hl);
      });
      return;
    }

    /* 架构视图 */
    state.domains.forEach(function (d) {
      var card = state.cardEls[d.id];
      if (!card) return;
      card.classList.remove('flow-active');
      var isSel = state.selectedId === d.id;
      var isMatch = !!matched && !!matched[d.id];
      card.classList.toggle('selected', isSel);
      card.classList.toggle('match', !!matched && isMatch);
      card.classList.toggle('dim', !!matched && !isMatch);
    });

    var hasSel = !!state.selectedId;
    var hasQuery = !!matched;
    state.edges.forEach(function (e) {
      if (!hasSel && !hasQuery) {
        e.el.classList.remove('hl', 'dim');
        return;
      }
      var connected = hasSel && (e.from === state.selectedId || e.to === state.selectedId);
      var bothMatch = hasQuery && !!matched[e.from] && !!matched[e.to];
      var hl = !!(connected || bothMatch);
      e.el.classList.toggle('hl', hl);
      e.el.classList.toggle('dim', !hl);
    });
  }

  /* ---------- 缩放 / 平移 ---------- */
  function updateTransform() {
    if (!dom.canvasEl) return;
    dom.canvasEl.style.transform = 'translate(' + state.panX.toFixed(1) + 'px, ' + state.panY.toFixed(1) + 'px) scale(' + state.scale.toFixed(3) + ')';
    if (dom.zoomLabelEl) dom.zoomLabelEl.textContent = Math.round(state.scale * 100) + '%';
    if (dom.zoomOutEl) dom.zoomOutEl.disabled = state.scale <= MIN_SCALE + 0.0001;
    if (dom.zoomInEl) dom.zoomInEl.disabled = state.scale >= MAX_SCALE - 0.0001;
  }

  function stageSize() {
    var rect = dom.stageEl.getBoundingClientRect();
    return {
      w: rect.width || window.innerWidth || 1024,
      h: rect.height || window.innerHeight || 720
    };
  }

  function computeFitScale() {
    var s = stageSize();
    var fit = (s.w - 32) / state.canvasW;
    return clamp(fit, 0.1, 1);
  }

  function centerAt(scale) {
    var s = stageSize();
    var panX = (s.w - state.canvasW * scale) / 2;
    var panY = (s.h - state.canvasH * scale) / 2;
    if (panY < 16) panY = 16;
    return { panX: panX, panY: panY };
  }

  function fitView() {
    var fit = computeFitScale();
    state.fitScale = fit;
    state.scale = fit;
    var pos = centerAt(fit);
    state.panX = pos.panX;
    state.panY = pos.panY;
    state.manualPan = false;
    updateTransform();
  }

  function handleResize() {
    if (!dom.stageEl) return;
    state.fitScale = computeFitScale();
    if (!state.manualPan) {
      state.scale = state.fitScale;
      var pos = centerAt(state.scale);
      state.panX = pos.panX;
      state.panY = pos.panY;
    }
    updateTransform();
  }

  function zoomBy(delta, anchorX, anchorY) {
    var oldScale = state.scale;
    var next = Math.round((oldScale + delta) * 100) / 100;
    next = clamp(next, MIN_SCALE, MAX_SCALE);
    if (Math.abs(next - oldScale) < 1e-6) return;
    var ax = anchorX;
    var ay = anchorY;
    if (typeof ax !== 'number' || typeof ay !== 'number') {
      var s = stageSize();
      ax = s.w / 2;
      ay = s.h / 2;
    }
    var ratio = next / oldScale;
    state.panX = ax - (ax - state.panX) * ratio;
    state.panY = ay - (ay - state.panY) * ratio;
    state.scale = next;
    state.manualPan = true;
    updateTransform();
  }

  /* ---------- 事件绑定 ---------- */
  function bindEvents() {
    /* 搜索 */
    dom.searchEl.addEventListener('input', function () {
      state.query = dom.searchEl.value || '';
      updateHighlights();
      if (state.view === 'flow') updateFlowListState();
    });

    /* 视图切换 */
    var tabs = dom.viewTabsEl.querySelectorAll('.tab-btn');
    for (var i = 0; i < tabs.length; i++) {
      (function (btn) {
        btn.addEventListener('click', function () {
          switchView(btn.getAttribute('data-view'));
        });
      })(tabs[i]);
    }

    /* 缩放按钮 */
    dom.zoomInEl.addEventListener('click', function () { zoomBy(ZOOM_STEP); });
    dom.zoomOutEl.addEventListener('click', function () { zoomBy(-ZOOM_STEP); });
    dom.zoomResetEl.addEventListener('click', function () { fitView(); });

    /* 滚轮缩放 */
    dom.stageEl.addEventListener('wheel', function (e) {
      e.preventDefault();
      var rect = dom.stageEl.getBoundingClientRect();
      var delta = e.deltaY < 0 ? ZOOM_STEP : -ZOOM_STEP;
      zoomBy(delta, e.clientX - rect.left, e.clientY - rect.top);
    }, { passive: false });

    /* 背景拖拽平移 */
    dom.stageEl.addEventListener('pointerdown', function (e) {
      if (e.pointerType === 'mouse' && e.button !== 0) return;
      var target = e.target;
      if (target && target.closest && target.closest('.card')) return;
      drag = {
        id: e.pointerId,
        x: e.clientX,
        y: e.clientY,
        panX: state.panX,
        panY: state.panY,
        moved: false
      };
      try { dom.stageEl.setPointerCapture(e.pointerId); } catch (err) { /* noop */ }
      dom.stageEl.classList.add('panning');
    });
    dom.stageEl.addEventListener('pointermove', function (e) {
      if (!drag || e.pointerId !== drag.id) return;
      var dx = e.clientX - drag.x;
      var dy = e.clientY - drag.y;
      if (!drag.moved && (Math.abs(dx) + Math.abs(dy) > 2)) drag.moved = true;
      if (drag.moved) {
        state.panX = drag.panX + dx;
        state.panY = drag.panY + dy;
        state.manualPan = true;
        updateTransform();
      }
    });
    function endDrag(e) {
      if (!drag) return;
      if (e && typeof e.pointerId === 'number' && e.pointerId !== drag.id) return;
      try { dom.stageEl.releasePointerCapture(drag.id); } catch (err) { /* noop */ }
      drag = null;
      dom.stageEl.classList.remove('panning');
    }
    dom.stageEl.addEventListener('pointerup', endDrag);
    dom.stageEl.addEventListener('pointercancel', endDrag);

    /* 详情关闭 */
    dom.detailCloseEl.addEventListener('click', function () { closeDetail(); });

    /* 流程控制 */
    dom.flowPrevEl.addEventListener('click', function () { stopPlay(); prevStep(); });
    dom.flowNextEl.addEventListener('click', function () { stopPlay(); nextStep(); });
    dom.flowPlayEl.addEventListener('click', function () { togglePlay(); });

    /* Esc */
    document.addEventListener('keydown', function (e) {
      if (e.key === 'Escape' || e.key === 'Esc') {
        if (state.playing) stopPlay();
        if (state.selectedId) closeDetail();
      }
    });

    /* resize */
    window.addEventListener('resize', handleResize);
    if (typeof ResizeObserver !== 'undefined') {
      try {
        var ro = new ResizeObserver(function () { handleResize(); });
        ro.observe(dom.stageEl);
      } catch (err) { /* noop */ }
    }
  }

  /* ---------- 初始化 ---------- */
  function cacheDom() {
    dom.titleEl = document.getElementById('page-title');
    dom.subtitleEl = document.getElementById('page-subtitle');
    dom.statsEl = document.getElementById('stats');
    dom.searchEl = document.getElementById('search-input');
    dom.viewTabsEl = document.getElementById('view-tabs');
    dom.zoomInEl = document.getElementById('zoom-in');
    dom.zoomOutEl = document.getElementById('zoom-out');
    dom.zoomResetEl = document.getElementById('zoom-reset');
    dom.zoomLabelEl = document.getElementById('zoom-label');
    dom.contentEl = document.getElementById('content');
    dom.stageEl = document.getElementById('stage');
    dom.canvasEl = document.getElementById('canvas');
    dom.layersEl = document.getElementById('layers');
    dom.svgEl = document.getElementById('edges');
    dom.detailEl = document.getElementById('detail');
    dom.detailBody = document.getElementById('detail-body');
    dom.detailCloseEl = document.getElementById('detail-close');
    dom.flowListPaneEl = document.getElementById('flow-list-pane');
    dom.flowListEl = document.getElementById('flow-list');
    dom.flowPaneEl = document.getElementById('flow-pane');
    dom.flowTitleEl = document.getElementById('flow-title');
    dom.flowDescEl = document.getElementById('flow-desc');
    dom.flowStepsEl = document.getElementById('flow-steps');
    dom.flowPrevEl = document.getElementById('flow-prev');
    dom.flowNextEl = document.getElementById('flow-next');
    dom.flowPlayEl = document.getElementById('flow-play');
  }

  function init() {
    if (initialized) return;
    initialized = true;
    cacheDom();
    if (!dom.stageEl) return;

    loadData();
    buildLayout();
    renderEdges();
    renderCanvas();
    renderHeader();
    renderDetail(null);
    renderFlowList();
    bindEvents();
    updateHighlights();
    fitView();
  }

  if (typeof document !== 'undefined') {
    if (document.readyState === 'loading') {
      document.addEventListener('DOMContentLoaded', init);
    } else {
      init();
    }
  }
})();
